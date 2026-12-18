--!strict
-- Boats (brother A 2026-12-10: "also transportation", then "couple different boats, add something they have in
-- Florida", "boat physics", "a better graphic boat 3d"). Places are 200-800 studs from the raft, so a crew can craft a
-- boat (Config.CRAFT_RECIPES): a Dinghy from the drowned marina, a Jet Ski (fast) or a Florida swamp Airboat (big fan,
-- 4 seats, slides in turns). Boats per player (brother A 2026-12-12: "only each player can spawn 1 at a time but any
-- player in crew can use too and other can hijack"): each player has at most ONE of their own boats out, moored at
-- their crew raft's east edge in its own spot (a crew of 4 can have 4 boats out). A player who owns several kinds
-- picks which one is out (Remotes.BoatPick from the bag's anchor button; default: the newest one they got, else the
-- best); the old one fades out with a splash and the new one fades in. Model attribute Owner = that player's UserId;
-- player attribute BoatPick = the kind they have out. Leaving the game or the crew takes your boat away (after riders
-- get off). One of each kind: the craft bench refuses a kind you own unless it was stolen from you (player attribute
-- BoatStolen_<kind>). Theft with Config.BOAT_THEFT.ThiefKeeps: a thief who gets away (AwayStuds / KeepSeconds) keeps
-- it (the owner loses it); it stays "hot" (model attribute Stolen): the thief's crew must pick the lock for every
-- drive; the old owner's crew picking it back recovers it (the boat back if they have none, else RecoverPayout coins).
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
local CityObstacles = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("CityObstacles"))
local BoatSim = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("BoatSim"))
local HelmLook = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("HelmLook"))
local ShotNow = require(script.Parent.Parent:WaitForChild("ShotNow"))
local HeldPbr = require(script.Parent.Parent:WaitForChild("HeldPbr"))
local RaftService = require(script.Parent:WaitForChild("RaftService"))
local InventoryService = require(script.Parent:WaitForChild("InventoryService"))

local BoatService = {}

local SEA_Y = Config.RAFT_DECK_Y -- the terrain sea's top (it rounds up to the deck's middle)
local HULL_Y = SEA_Y + 0.35

type Boat = {
	raft: Model,
	kind: string,
	owner: Player?, -- the player who has it out (nil: a Studio test boat)
	key: any, -- its key in boats: the owner, a test name, or a fresh table once it is only waiting to go away
	slot: number, -- its own mooring spot on the raft (1 = middle of the east edge)
	gone: boolean, -- fading out to be removed
	doomed: boolean, -- goes away as soon as nobody is aboard
	stolenAt: Vector3, -- where the thief took the wheel (Config.BOAT_THEFT AwayStuds)
	stolenClock: number, -- os.clock the thief took the wheel (KeepSeconds)
	hot: boolean, -- kept by a thief: every drive needs a Lock Pick; the old owner's crew can take it back
	fromUserId: number, -- hot: the player it was stolen from
	fromCrew: any, -- hot: their CrewId then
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
local boats: { [any]: Boat } = {} -- by owner Player (one each), or a test name (BoatDebug)
local leaving: { [Boat]: boolean } = {} -- fading out: still holds its mooring spot
local fakes: { [string]: { raft: Model, kind: string } } = {} -- Studio tests: a made-up crewmate's boat (BoatDebug)
local pickOf: { [Player]: string } = {} -- the kind each player has out
local seen: { [Player]: { [string]: number } } = {} -- boat counts last time (a new one = their pick)
local lastPick: { [Player]: number } = {}
local payCount = 0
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

-- Where a boat waits: off the raft's easternmost edge floor, bow out to sea. Each boat has its own spot (slot) along
-- that edge: 1 in the middle, 2 behind, 3 ahead, 4 two behind... so a crew's boats never overlap.
local SLOT_STUDS = 0
for _, info in Config.BOATS do
	SLOT_STUDS = math.max(SLOT_STUDS, info.Size.Z + 2)
end
-- Verify a boat's center and full XZ footprint are strictly in open water and outside every raft's XZ bounding box.
local function isClearOpenWater(cf: CFrame, kind: string): boolean
	local info = Config.BOATS[kind]
	local hx = if info then info.Size.X * 0.5 else 3
	local hz = if info then info.Size.Z * 0.5 else 5
	if not BoatSim.OpenWater(cf.Position, SEA_Y) then
		return false
	end
	for _, sx in { -1, 1 } do
		for _, sz in { -1, 1 } do
			local corner = cf:PointToWorldSpace(Vector3.new(sx * hx, 0, sz * hz))
			if not BoatSim.OpenWater(Vector3.new(corner.X, SEA_Y, corner.Z), SEA_Y) then
				return false
			end
		end
	end
	local rafts = workspace:FindFirstChild("Rafts")
	if rafts then
		for _, r in rafts:GetChildren() do
			if r:IsA("Model") then
				local rcf, rsz = r:GetBoundingBox()
				local loc = rcf:PointToObjectSpace(cf.Position)
				local pad = 4.5
				if math.abs(loc.X) <= (rsz.X * 0.5 + hx + pad) and math.abs(loc.Z) <= (rsz.Z * 0.5 + hz + pad) then
					return false
				end
			end
		end
	end
	return true
end

local function mooring(raft: Model, kind: string, slot: number): CFrame?
	local best: BasePart? = nil
	for _, p in Light.EdgePieces(raft) do
		if not best or p.Position.X > best.Position.X then
			best = p
		end
	end
	if not best then
		return nil
	end
	local rcf, rsz = raft:GetBoundingBox()
	local step = math.floor(slot / 2) * (if slot % 2 == 0 then 1 else -1)
	local z = best.Position.Z + step * SLOT_STUDS
	local halfBoatX = Config.BOATS[kind].Size.X / 2
	local eastEdgeX = math.max(best.Position.X + best.Size.X / 2, rcf.Position.X + rsz.X / 2)
	local at = Vector3.new(eastEdgeX + halfBoatX + 6, HULL_Y, z)
	for _ = 1, 12 do
		local cand = CFrame.lookAt(at, at + Vector3.new(0, 0, -1))
		if isClearOpenWater(cand, kind) then
			return cand
		end
		at += Vector3.new(6, 0, 0)
	end
	return CFrame.lookAt(at, at + Vector3.new(0, 0, -1))
end

-- The lowest mooring spot on this raft that no other boat (or one still fading away) holds.
local function freeSlot(raft: Model, except: Boat?): number
	local used: { [number]: boolean } = {}
	for _, b in boats do
		if b.raft == raft and b ~= except then
			used[b.slot] = true
		end
	end
	for b in leaving do
		if b.raft == raft then
			used[b.slot] = true
		end
	end
	local i = 1
	while used[i] do
		i += 1
	end
	return i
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
	SalvageSub = function(m: Model)
		local o = CFrame.new()
		local yellow = Color3.fromRGB(238, 192, 42)
		local darkYellow = Color3.fromRGB(196, 148, 24)
		local steel = Color3.fromRGB(58, 68, 78)
		local darkSteel = Color3.fromRGB(36, 42, 50)
		local glass = Color3.fromRGB(130, 225, 255)
		local lamp = Color3.fromRGB(255, 240, 195)
		-- Pressure hull (16 studs long) + glass bow viewport dome + tapered stern
		m.PrimaryPart = part(m, "Hull", Vector3.new(5.4, 3.8, 13.6), o, yellow, Enum.Material.Metal)
		local upperHull = part(m, "UpperHull", Vector3.new(11.6, 4.4, 4.4), o * CFrame.new(0, 0.25, 0.4) * CFrame.Angles(0, math.rad(90), 0), yellow, Enum.Material.Metal)
		upperHull.Shape = Enum.PartType.Cylinder
		local dome = part(m, "BowDome", Vector3.new(4.2, 4.2, 4.2), o * CFrame.new(0, 0.2, -6.2), glass, Enum.Material.Glass)
		dome.Shape = Enum.PartType.Ball
		dome.Transparency = 0.32
		local sternCone = part(m, "SternCone", Vector3.new(3.2, 3.4, 3.4), o * CFrame.new(0, 0.1, 6.8) * CFrame.Angles(0, math.rad(90), 0), darkYellow, Enum.Material.Metal)
		sternCone.Shape = Enum.PartType.Cylinder
		-- Side steel ballast tanks, diving planes & twin bow floodlight pods
		for _, x in { -1, 1 } do
			part(m, "BallastTank", Vector3.new(1.25, 1.85, 9.6), o * CFrame.new(x * 2.95, -0.65, 0.4), steel, Enum.Material.Metal)
			part(m, "BowPlane", Vector3.new(1.8, 0.28, 1.9), o * CFrame.new(x * 3.45, 0.1, -3.6), darkSteel, Enum.Material.Metal)
			part(m, "SternPlane", Vector3.new(1.4, 0.24, 1.5), o * CFrame.new(x * 2.1, 0.1, 6.8), darkSteel, Enum.Material.Metal)
			part(m, "FloodlightPod", Vector3.new(0.85, 0.85, 1.15), o * CFrame.new(x * 2.1, -0.25, -7.2), darkSteel, Enum.Material.Metal)
			part(m, "FloodlightLens", Vector3.new(0.68, 0.68, 0.22), o * CFrame.new(x * 2.1, -0.25, -7.82), lamp, Enum.Material.Neon)
		end
		-- Conning tower / sail, top hatch, periscope & stern rudder fin
		part(m, "ConningTower", Vector3.new(2.4, 2.6, 4.6), o * CFrame.new(0, 3.1, -0.6), yellow, Enum.Material.Metal)
		part(m, "TowerRim", Vector3.new(2.55, 0.42, 4.8), o * CFrame.new(0, 4.45, -0.6), darkSteel, Enum.Material.Metal)
		local periscope = part(m, "Periscope", Vector3.new(1.9, 0.32, 0.32), o * CFrame.new(0, 5.4, -1.2) * CFrame.Angles(0, 0, math.rad(90)), steel, Enum.Material.Metal)
		periscope.Shape = Enum.PartType.Cylinder
		part(m, "SternFin", Vector3.new(0.32, 2.8, 2.2), o * CFrame.new(0, 1.35, 7.1), darkSteel, Enum.Material.Metal)
		-- 4 seats inside the pressurized cabin: Driver (front) + 3 Salvage Crew seats
		seatOf(m, "DriverSeat", o * CFrame.new(0, 0.35, -3.2), Vector3.new(1.6, 0.4, 1.6), true)
		seatOf(m, "Seat1", o * CFrame.new(-1.35, 0.35, 0.2), Vector3.new(1.4, 0.4, 1.4), false)
		seatOf(m, "Seat2", o * CFrame.new(1.35, 0.35, 0.2), Vector3.new(1.4, 0.4, 1.4), false)
		seatOf(m, "Seat3", o * CFrame.new(0, 0.35, 2.8), Vector3.new(1.4, 0.4, 1.4), false)
		for _, d in m:GetChildren() do
			if d:IsA("BasePart") and not d:IsA("Seat") and not d:IsA("VehicleSeat") then
				d.CastShadow = true
			end
		end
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

-- Auto-bind imported model for SalvageSub from ReplicatedStorage.Assets.SalvageSub (or fallback root)
local function importedSubLook(): Instance?
	local assets = ReplicatedStorage:FindFirstChild("Assets")
	local found = (assets and assets:FindFirstChild("SalvageSub")) or ReplicatedStorage:FindFirstChild("SalvageSub")
	if found and (found:IsA("Model") or found:IsA("BasePart")) then
		return found
	end
	return nil
end

-- A Studio AI mesh for this boat, if the shared place has one (MapService moved Workspace.Map to MapTemplates).
local function meshLook(kind: string): Instance?
	if kind == "SalvageSub" then
		local fbx = importedSubLook()
		if fbx then
			return fbx
		end
	end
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
	-- Real PBR boat (Config.BOAT_PBR, boatpbr.py): built in this boat space, so it sits at its box centre; seats move
	-- to its benches/chair when it says so. Not loaded yet (or failed) = the older looks below.
	local pbr = HeldPbr.BoatReady(kind)
	local pbrDef = (Config :: any).BOAT_PBR and (Config :: any).BOAT_PBR[kind]
	local look = if pbr then nil else meshLook(kind)
	if pbr and pbrDef then
		local mp = pbr:Clone()
		mp.Name = "Look"
		mp.CFrame = CFrame.new(pbrDef.Offset or Vector3.zero)
		mp.CastShadow = true
		mp.Parent = m
		for name, at in pbrDef.Seats or {} do
			local s = m:FindFirstChild(name)
			if s and s:IsA("BasePart") then
				s.CFrame = CFrame.new(at)
			end
		end
		for _, d in m:GetChildren() do
			if d:IsA("BasePart") and d ~= mp and not d:IsA("Seat") and not d:IsA("VehicleSeat") then
				d.Transparency = 1
			end
		end
	elseif look then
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
		local yaw = math.rad(tonumber(look:GetAttribute("Yaw")) or (if kind == "SalvageSub" then (Config.SALVAGE_SUB.FbxYawDeg or 0) else 0))
		local turned = math.abs(math.sin(yaw)) > 0.7 -- turned a quarter: its length is along X
		local long = if turned then size.X else size.Z
		local scale = info.Size.Z / math.max(long, 0.1)
		local yLift = if kind == "SalvageSub" then -2.2 else -0.6
		if clone:IsA("Model") then
			clone:ScaleTo(clone:GetScale() * scale)
			cf, size = clone:GetBoundingBox()
			clone:PivotTo(CFrame.new(0, size.Y / 2 + yLift, 0) * CFrame.Angles(0, yaw, 0) * (cf:Inverse() * clone:GetPivot()))
		elseif clone:IsA("BasePart") then
			clone.Size *= scale
			clone.CFrame = CFrame.new(0, clone.Size.Y / 2 + yLift, 0) * CFrame.Angles(0, yaw, 0) * (cf.Rotation)
		end
		if kind == "SalvageSub" then
			if clone:IsA("BasePart") then
				clone.CastShadow = true
			else
				for _, d in clone:GetDescendants() do
					if d:IsA("BasePart") then
						d.CastShadow = true
					end
				end
			end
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
	local helmAt = Config.BOAT_HELM[kind]
	if helmAt then -- the boat's own handlebar (the same one the driver holds in first person, HelmLook)
		local helm = HelmLook.Model(helmAt.Kind, kind, helmAt.Scale)
		helm:PivotTo(helmAt.At)
		helm.Parent = m
	end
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
	if kind == "SalvageSub" then
		m:SetAttribute("SonarFiredAt", 0)
		m:SetAttribute("SubDepth", 0)
		-- Twin warm-white underwater bow floodlights (attached to Hull so they work with imported assets & procedural fallback)
		for i, sx in { -2.1, 2.1 } do
			local att = Instance.new("Attachment")
			att.Name = `SubFloodlight{i}`
			att.CFrame = CFrame.new(sx, -0.25, -7.85)
			att.Parent = hull
			local spot = Instance.new("SpotLight")
			spot.Name = "Floodlight"
			spot.Color = Color3.fromRGB(255, 240, 200)
			spot.Brightness = 3.5
			spot.Range = 64
			spot.Angle = 58
			spot.Face = Enum.NormalId.Front
			spot.Shadows = true
			spot.Parent = att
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
	if kind == "Dinghy" and not look and not pbr then
		DinghyLook.Dress(m) -- B-AI: Studio AI mesh skin (Config.BOAT_LOOK) when the place has no DinghyLook template
	end
	return m, seat
end

-- Backwards-compatible mapping so legacy "MilitaryTank" save strings seamlessly resolve to "SalvageSub".
local function normalizeKind(kind: any): string
	if kind == "MilitaryTank" then
		return "SalvageSub"
	end
	return if typeof(kind) == "string" then kind else ""
end

local function count(p: Player, kind: string): number
	local n = (p:GetAttribute(`Item_{kind}`) :: number?) or 0
	if kind == "SalvageSub" then
		n += (p:GetAttribute("Item_MilitaryTank") :: number?) or 0
	end
	return n
end

-- The kind this player has out: the one they picked, else the newest they got, else their best. nil = owns none.
local function chosen(p: Player): string?
	local counts = seen[p]
	local first = counts == nil
	counts = counts or {}
	seen[p] = counts
	local best: string? = nil
	for _, k in Config.BOAT_ORDER do
		local n = count(p, k)
		if not first and n > (counts[k] or 0) then
			pickOf[p] = k -- just made or got one: that one comes out
		end
		counts[k] = n
		if n > 0 then
			best = k
		end
	end
	local pk = pickOf[p]
	if not (pk and count(p, pk) > 0) then
		pk = best
		pickOf[p] = best :: any
	end
	if p:GetAttribute("BoatPick") ~= pk then
		p:SetAttribute("BoatPick", pk)
	end
	return pk
end

local function sitIn(player: Player, seat: Seat | VehicleSeat, b: Boat)
	if RaftService.GetPlayRaft(player) ~= b.raft or b.returning or b.gone then
		return -- only the crew uses the crew's boat (another crew needs a Lock Pick: tryPick)
	end
	if b.hot and seat == (b.seat :: any) then
		return -- a stolen boat: driving it needs a Lock Pick every time (tryPick)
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
local recover: (Boat, Player) -> ()
local checkReturn: (Boat, number) -> ()

-- Air-tight submarine cabin tracking: sets player attribute InSubmarine = true while seated in SalvageSub.
local subRiders: { [Player]: Model } = {}
local function syncSubOccupants(b: Boat)
	if b.kind ~= "SalvageSub" then
		return
	end
	local seated: { [Player]: boolean } = {}
	for _, s in b.model:GetChildren() do
		if (s:IsA("Seat") or s:IsA("VehicleSeat")) and s.Occupant then
			local p = Players:GetPlayerFromCharacter(s.Occupant.Parent)
			if p then
				seated[p] = true
				subRiders[p] = b.model
				if p:GetAttribute("InSubmarine") ~= true then
					p:SetAttribute("InSubmarine", true)
				end
			end
		end
	end
	for p, subModel in table.clone(subRiders) do
		if subModel == b.model and not seated[p] then
			subRiders[p] = nil
			if p.Parent and p:GetAttribute("InSubmarine") ~= nil then
				p:SetAttribute("InSubmarine", nil)
			end
		end
	end
end

local function make(key: any, owner: Player?, raft: Model, kind: string, at: CFrame?): Boat?
	kind = normalizeKind(kind)
	local slot = freeSlot(raft)
	local home = at or mooring(raft, kind, slot)
	if not home then
		return nil
	end
	local model, seat = build(raft, kind, home)
	model:SetAttribute("Owner", if owner then owner.UserId else -1)
	local _, yaw, _ = home:ToOrientation()
	local b: Boat = { raft = raft, kind = kind, owner = owner, key = key, slot = slot, gone = false, doomed = false, stolenAt = Vector3.zero, stolenClock = 0, hot = false, fromUserId = 0, fromCrew = nil, model = model, seat = seat, sim = BoatSim.New(home.Position, yaw), home = home, idleSince = os.clock(), sentAt = 0, posedAt = 0, free = BoatSim.Free(model, SEA_Y, function() return CityObstacles.For(raft) end), driveT = 0, driveAt = 0, drivePos = home.Position, boostUntil = 0, boostReady = 0, returning = false, checkedAt = 0, ownerAtSince = 0, thief = nil, stolenLeftAt = 0, warned = {} }
	boats[key] = b
	byModel[model] = b
	-- it fades in (BoatMarks.client: fully faded until FadeInAt, then back in)
	local serverNow = workspace:GetServerTimeNow()
	model:SetAttribute("FadeOutAt", serverNow - Config.BOAT_RETURN.FadeSeconds)
	model:SetAttribute("FadeInAt", serverNow)
	for _, s in model:GetChildren() do
		local prompt = (s:FindFirstChild("DrivePrompt") or s:FindFirstChild("RidePrompt")) :: ProximityPrompt?
		if prompt and (s:IsA("Seat") or s:IsA("VehicleSeat")) then
			local sitPart = s :: Seat
			prompt.Triggered:Connect(function(player)
				sitIn(player, sitPart, b)
			end)
			sitPart:GetPropertyChangedSignal("Occupant"):Connect(function()
				prompt.Enabled = sitPart.Occupant == nil
				syncSubOccupants(b)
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

local function openWater(at: Vector3): boolean
	return BoatSim.OpenWater(at, SEA_Y)
end
local function blocked(b: Boat, from: Vector3, dir: Vector3, dist: number): boolean
	if BoatSim.Blocked(b.model, from, dir, dist) ~= nil then
		return true
	end
	-- the canal levee and bridge pillars are drawn on screens only: the server knows them as boxes (CityObstacles)
	local boxes = CityObstacles.For(b.raft)
	return boxes ~= nil and CityObstacles.Hit(boxes, from, dir, dist) ~= nil
end

-- Every rider flies off the boat (up and over the bow) and takes a little damage.
local function crash(b: Boat, forward: Vector3)
	local f = Config.BOAT_CRASH_FLING
	local fling = Vector3.new(0, f.Y, 0) + forward * -f.Z
	for _, s in b.model:GetChildren() do
		if (s:IsA("Seat") or s:IsA("VehicleSeat")) and s.Occupant then
			local hum = s.Occupant :: Humanoid
			if Config.PLAYER_KNOCKBACK then -- off: riders stay seated and only take the damage
				local weld = s:FindFirstChild("SeatWeld")
				if weld then
					weld:Destroy()
				end
				hum.Sit = false
			end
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

-- Takes a boat away for good (its owner switched, left the game or the crew): fade out with a splash, then gone. Not
-- while anyone is aboard (returns false: the next sync tries again).
local function retire(b: Boat): boolean
	if b.gone then
		return true
	end
	if anyAboard(b) then
		return false
	end
	b.gone = true
	if b.kind == "SalvageSub" then
		for p, subModel in table.clone(subRiders) do
			if subModel == b.model then
				subRiders[p] = nil
				if p.Parent and p:GetAttribute("InSubmarine") ~= nil then
					p:SetAttribute("InSubmarine", nil)
				end
			end
		end
	end
	if boats[b.key] == b then
		boats[b.key] = nil
	end
	leaving[b] = true
	for _, d in b.model:GetDescendants() do
		if d:IsA("ProximityPrompt") then
			d.Enabled = false
		end
	end
	b.model:SetAttribute("FadeInAt", nil)
	b.model:SetAttribute("FadeOutAt", workspace:GetServerTimeNow())
	splash(b, 0.5)
	task.delay(Config.BOAT_RETURN.FadeSeconds + 0.1, function()
		leaving[b] = nil
		byModel[b.model] = nil
		b.model:Destroy()
	end)
	return true
end

-- Not anyone's boat any more: it goes away as soon as nobody is aboard (sync retires it).
local function doom(b: Boat)
	if boats[b.key] == b then
		boats[b.key] = nil
	end
	if typeof(b.key) == "string" then
		fakes[b.key] = nil
	end
	b.doomed = true
	b.key = {}
	boats[b.key] = b
	retire(b)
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
			if p == b.owner and (root.Position - home).Magnitude <= R.OwnerAtRaftStuds then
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
	local ownCrew = RaftService.GetPlayRaft(player) == b.raft
	if ownCrew and not b.hot then
		return -- your own crew's boat: just Drive
	end
	local recovering = not ownCrew and b.hot
		and (player.UserId == b.fromUserId or (b.fromCrew ~= nil and player:GetAttribute("CrewId") == b.fromCrew))
	if not recovering and not (T and (T :: any).AllowPvpTheft == true) then
		return -- Co-op Flooded Florida story mode: no Battle-Royale boat hijacking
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
	if ownCrew then
		-- a stolen boat of your crew: each drive uses a pick (a short beep, no alarm)
		InventoryService.Remove(player, "LockPick", 1)
		b.model:SetAttribute("WarnAt", serverNow)
		b.seat:Sit(hum)
		return
	end
	if recovering then
		recover(b, player)
		return
	end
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
	b.stolenAt = b.sim.pos
	b.stolenClock = now
	b.seat:Sit(hum)
	if not T.ThiefKeeps and b.owner then
		b.owner:SetAttribute(`BoatStolen_{b.kind}`, true) -- it was stolen: the owner may make that kind again
	end
end

-- Tell a player's screen: a boat or coins came their way (BoatMarks.client shows the burst and the card).
local function payPop(p: Player, item: string, n: number, at: Vector3)
	payCount += 1
	p:SetAttribute("BoatPay", `{item}|{math.floor(at.X)},{math.floor(at.Y)},{math.floor(at.Z)}|{n}|{payCount}`)
end

-- The old owner's crew picked their stolen boat back: the thief's crew loses it, it goes away with a splash, and the
-- old owner gets it back (moored at their raft) if they have none of that kind, else RecoverPayout coins.
recover = function(b: Boat, player: Player)
	InventoryService.Remove(player, "LockPick", 1)
	local holder = b.owner
	if holder and holder.Parent and InventoryService.Get(holder, b.kind) > 0 then
		InventoryService.Remove(holder, b.kind, 1)
	end
	local at = b.sim.pos
	local from = Players:GetPlayerByUserId(b.fromUserId)
	local to = if from and RaftService.GetPlayRaft(from) ~= nil then from else player
	b.model:SetAttribute("AlarmUntil", nil)
	doom(b)
	if count(to, b.kind) <= 0 and InventoryService.HasRoom(to, b.kind) then
		InventoryService.Add(to, b.kind, 1) -- the boat is theirs again (sync brings it to their raft)
		to:SetAttribute(`BoatStolen_{b.kind}`, nil)
		pickOf[to] = b.kind
		payPop(to, b.kind, 1, at)
	else
		local coins = Config.BOAT_THEFT.RecoverPayout[b.kind] or 0
		InventoryService.Add(to, "Coins", coins)
		payPop(to, "Coins", coins, at)
	end
end

-- The thief got away with it (Config.BOAT_THEFT ThiefKeeps): the owner loses it (💔, may make that kind again) and it
-- becomes the thief's own boat, moored at their raft, hot (Stolen). A thief who already owns that kind can't keep a
-- second one: it goes away once they get off.
local function handOver(b: Boat, thief: Player)
	local owner = b.owner
	if owner and owner.Parent then
		if InventoryService.Get(owner, b.kind) > 0 then
			InventoryService.Remove(owner, b.kind, 1)
		end
		owner:SetAttribute(`BoatStolen_{b.kind}`, true)
	end
	b.thief, b.stolenLeftAt = nil, 0
	b.model:SetAttribute("Thief", nil)
	b.model:SetAttribute("AlarmUntil", workspace:GetServerTimeNow())
	local raft = RaftService.GetPlayRaft(thief)
	local slot = if raft then freeSlot(raft, b) else 1
	local home = if raft then mooring(raft, b.kind, slot) else nil
	if not raft or not home or InventoryService.Get(thief, b.kind) > 0 or not InventoryService.HasRoom(thief, b.kind) then
		doom(b)
		return
	end
	if typeof(b.key) == "string" then
		fakes[b.key] = nil
	end
	if boats[b.key] == b then
		boats[b.key] = nil
	end
	local old = boats[thief]
	if old then -- one of your own out at a time: the one you had out goes (as soon as nobody is on it)
		doom(old)
	end
	InventoryService.Add(thief, b.kind, 1)
	pickOf[thief] = b.kind
	b.hot = true
	b.fromUserId = if owner then owner.UserId else -1
	b.fromCrew = b.model:GetAttribute("CrewId")
	b.owner, b.key, b.raft, b.slot, b.home = thief, thief, raft, slot, home
	b.warned = {}
	b.model:SetAttribute("Stolen", true)
	b.model:SetAttribute("Owner", thief.UserId)
	b.model:SetAttribute("Raft", raft.Name)
	b.model:SetAttribute("CrewId", thief:GetAttribute("CrewId"))
	boats[thief] = b
	chosen(thief)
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
	if info.Submersible then
		sim.depth = BoatSim.ClampDepth(sim.pos, sim.depth, SEA_Y)
		if b.model:GetAttribute("SubDepth") ~= sim.depth then
			b.model:SetAttribute("SubDepth", sim.depth)
		end
		-- Air-tight pressurized cabin: keep seated crew oxygen topped up while submerged
		for _, s in b.model:GetChildren() do
			if (s:IsA("Seat") or s:IsA("VehicleSeat")) and s.Occupant then
				local p = Players:GetPlayerFromCharacter(s.Occupant.Parent)
				if p then
					if p:GetAttribute("InSubmarine") ~= true then
						p:SetAttribute("InSubmarine", true)
					end
					local maxAir = (p:GetAttribute("AirMax") :: number?) or Config.AIR_SECONDS
					if p:GetAttribute("Air") ~= maxAir then
						p:SetAttribute("Air", maxAir)
					end
					if p:GetAttribute("Underwater") ~= nil then
						p:SetAttribute("Underwater", nil)
					end
				end
			end
		end
	end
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
	if thief and seat.Occupant and seat.Occupant.Parent == thief.Character and Config.BOAT_THEFT.ThiefKeeps
		and ((sim.pos - b.stolenAt).Magnitude > Config.BOAT_THEFT.AwayStuds or now - b.stolenClock >= Config.BOAT_THEFT.KeepSeconds) then
		handOver(b, thief) -- got away with it: it is the thief's boat now
		thief = nil
	end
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
		stateEvent:FireAllClients(b.model, sim.pos, sim.yaw, sim.vel, sim.yawRate, sim.thr, sim.steer, sim.bumpAt, serverNow, sim.depth, sim.diveRate)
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
	for _, b in table.clone(boats) do -- a copy: a thief getting away re-keys boats mid-step
		if not b.gone then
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
local function onDrive(player: Player, model: any, pos: any, yaw: any, vel: any, yawRate: any, t: any, depth: any, diveRate: any)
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
	if gap.Magnitude > 0.05 then
		if blocked(b, sim.pos, gap.Unit, gap.Magnitude) or not openWater(flatPos) then
			return
		end
	end
	if info.Submersible and finite(depth) then
		local S = Config.SALVAGE_SUB
		local since = if b.driveAt > 0 then math.clamp(t - b.driveT, 0, (now - b.driveAt) + 0.25) else (1 / H.SendHz)
		local maxStep = S.DiveSpeed * 1.45 * math.max(since, 1 / H.SendHz) + 2.5
		if math.abs(depth - sim.depth) <= maxStep then
			sim.depth = BoatSim.ClampDepth(flatPos, depth, SEA_Y)
			sim.diveRate = if finite(diveRate) then math.clamp(diveRate, -S.DiveSpeed * 1.2, S.DiveSpeed * 1.2) else 0
		end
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
	if b.hot and index == 1 then
		return -- a stolen boat's wheel needs a Lock Pick (tryPick)
	end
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

-- A crew boat of a kind on this raft (nil if none is out).
function BoatService.Get(raft: Model, kind: string?): Model?
	local targetKind = if kind then normalizeKind(kind) else "Dinghy"
	for _, b in boats do
		if b.raft == raft and b.kind == targetKind and not b.gone then
			return b.model
		end
	end
	return nil
end

-- The boat this player has out (nil if none).
function BoatService.GetOf(player: Player): Model?
	local b = boats[player]
	return b and b.model
end

-- Every boat in the right place: each player's picked boat out at their crew raft, the rest taken away (after riders
-- get off), each boat's CrewId up to date. Runs every 2 s and right after a pick.
local function sync()
	for key, b in boats do
		local want
		if b.doomed or not b.raft.Parent then
			want = false
		elseif typeof(key) == "string" then
			local f = fakes[key]
			want = f ~= nil and f.raft == b.raft and f.kind == b.kind
		else
			local p = key :: Player
			want = p.Parent ~= nil and RaftService.GetPlayRaft(p) == b.raft and chosen(p) == b.kind
		end
		if not want then
			retire(b)
		end
	end
	for _, b in boats do -- each boat knows its crew (BoatMarks.client: icon for the owner, arrow for crewmates)
		local raft = b.raft
		local ownerId = raft:GetAttribute("OwnerUserId")
		local raftOwner = if typeof(ownerId) == "number" then Players:GetPlayerByUserId(ownerId) else nil
		local crewId = if raftOwner then raftOwner:GetAttribute("CrewId") else raft:GetAttribute("CrewId")
		if b.model:GetAttribute("CrewId") ~= crewId then
			b.model:SetAttribute("CrewId", crewId)
		end
	end
	for _, p in Players:GetPlayers() do
		if not boats[p] then
			local raft = RaftService.GetPlayRaft(p)
			local kind = chosen(p)
			if kind and raft and raft.Parent and raft:GetAttribute("OriginX") ~= nil then
				local ok, err = pcall(make, p, p, raft, kind)
				if not ok then
					warn("BoatService:", err)
				end
			end
		end
	end
	for key, f in fakes do
		if not boats[key] and f.raft.Parent then
			local ok, err = pcall(make, key, nil, f.raft, f.kind)
			if not ok then
				warn("BoatService:", err)
			end
		end
	end
end

-- The player picks which of their boats is out (the bag's anchor button on a boat). Checked: a boat kind, they own it,
-- not too often.
local function onPick(player: Player, kind: any)
	kind = normalizeKind(kind)
	if not Config.BOATS[kind] or count(player, kind) <= 0 then
		return
	end
	local now = os.clock()
	if now - (lastPick[player] or 0) < 1 then
		return
	end
	lastPick[player] = now
	pickOf[player] = kind
	player:SetAttribute("BoatPick", kind)
	sync()
end

function BoatService.OwnerSpawn(player: Player, kind: string, at: CFrame?): Model?
	kind = normalizeKind(kind)
	if not Config.BOATS[kind] or player.Parent ~= Players then
		return nil
	end
	local raft = RaftService.GetPlayRaft(player)
	if not raft or not raft.Parent then
		return nil
	end
	local old = boats[player]
	if old and not retire(old) then
		return nil
	end
	pickOf[player] = kind
	seen[player] = seen[player] or {}
	player:SetAttribute(`Item_{kind}`, math.max(count(player, kind), 1))
	player:SetAttribute("BoatPick", kind)
	-- Never allow a boat to spawn inside any raft's XZ bounds or non-open water: route invalid CFrames through mooring().
	local safeAt: CFrame? = if typeof(at) == "CFrame" and isClearOpenWater(at, kind)
		then at
		else mooring(raft, kind, freeSlot(raft))
	local boat = make(player, player, raft, kind, safeAt)
	if boat then
		boat.model:SetAttribute("OwnerAdminSpawned", true)
		return boat.model
	end
	return nil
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
	local pickEvent = Instance.new("RemoteEvent")
	pickEvent.Name = "BoatPick" -- player -> server: (kind) this boat of mine out, checked in onPick
	pickEvent.Parent = remotes
	pickEvent.OnServerEvent:Connect(onPick)

	-- Server-authoritative SalvageSub defensive sonar pulse (any seated crew member, cooldown-gated)
	local subSonarEvent = Instance.new("RemoteEvent")
	subSonarEvent.Name = "SubSonar"
	subSonarEvent.Parent = remotes

	local function isSeatedIn(player: Player, b: Boat): boolean
		local char = player.Character
		if not char or b.kind ~= "SalvageSub" or not CanAct.Check(player) then
			return false
		end
		for _, s in b.model:GetChildren() do
			if (s:IsA("Seat") or s:IsA("VehicleSeat")) and s.Occupant and s.Occupant.Parent == char then
				return true
			end
		end
		return false
	end

	local lastSubSonar: { [Model]: number } = setmetatable({}, { __mode = "k" }) :: any
	local lastSubClaw: { [Player]: number } = setmetatable({}, { __mode = "k" }) :: any
	local SONAR_FOLDERS = { "Mutants", "Mimics", "NightHunters", "NeonBoss", "Iguanas", "Gators", "FinPools" }
	subSonarEvent.OnServerEvent:Connect(function(player: Player, model: any, mode: any)
		if typeof(model) ~= "Instance" then
			return
		end
		local b = byModel[model :: Model]
		if not b or not isSeatedIn(player, b) then
			return
		end
		local char = player.Character
		local hum = char and char:FindFirstChildOfClass("Humanoid")
		if mode == "Exit" then
			if hum then
				hum.Sit = false
				task.defer(function()
					if char and char.Parent and b.model.Parent then
						char:PivotTo(b.model:GetPivot() * CFrame.new(0, 4.8, 0))
					end
				end)
			end
			return
		end
		local S = Config.SALVAGE_SUB
		local now = workspace:GetServerTimeNow()
		if mode == "Claw" then
			if now - (lastSubClaw[player] or 0) < 0.8 then
				return
			end
			lastSubClaw[player] = now
			local origin = b.model:GetPivot().Position
			local lootFolder = workspace:FindFirstChild("SeaLoot")
			if not lootFolder then
				return
			end
			local InventoryService = require(script.Parent:WaitForChild("InventoryService")) :: any
			local HitMarkerService = require(script.Parent:WaitForChild("HitMarkerService")) :: any
			local reach = S.SalvageClawReach or 24
			local grabbed = 0
			for _, itemPart in lootFolder:GetChildren() do
				if itemPart:IsA("BasePart") and itemPart:GetAttribute("Picked") ~= true then
					if (itemPart.Position - origin).Magnitude <= reach then
						local item = itemPart:GetAttribute("Item")
						local amt = tonumber(itemPart:GetAttribute("Amount")) or 1
						if typeof(item) == "string" and InventoryService.Add(player, item, amt) > 0 then
							itemPart:SetAttribute("Picked", true)
							itemPart.Transparency = 1
							grabbed += 1
							HitMarkerService.Show(player, itemPart.Position, `+{amt} {item}`)
							task.delay(0.1, function()
								if itemPart.Parent then
									itemPart:Destroy()
								end
							end)
						end
					end
				end
			end
			if grabbed > 0 then
				subSonarEvent:FireClient(player, b.model, origin, reach, "Claw")
			end
			return
		end
		if now - (lastSubSonar[b.model] or 0) < S.SonarCooldown then
			return
		end
		local origin = b.model:GetPivot().Position
		if not finiteV(origin) then
			return
		end
		lastSubSonar[b.model] = now
		b.model:SetAttribute("SonarFiredAt", now)

		-- Defensive sonar shockwave: damages and pushes back real hostile sea creatures/enemies within SonarRadius
		local sonarGun = {
			Name = "SalvageSubSonar",
			Title = "Sonar Pulse",
			Icon = "📡",
			Power = (S.SonarDamage or 55) / 12,
			Push = S.SonarKnockback or 42,
		}
		for _, fname in SONAR_FOLDERS do
			local f = workspace:FindFirstChild(fname)
			if not f then
				continue
			end
			for _, inst in f:GetChildren() do
				if inst:GetAttribute("State") == "Beaten" or inst:GetAttribute("Dead") == true then
					continue
				end
				local pos: Vector3? = nil
				if inst:IsA("Model") then
					local p = inst.PrimaryPart or inst:FindFirstChild("Body") or inst:FindFirstChild("HumanoidRootPart") or inst:FindFirstChildWhichIsA("BasePart")
					pos = if p and p:IsA("BasePart") then p.Position else inst:GetPivot().Position
				elseif inst:IsA("BasePart") then
					pos = inst.Position
				end
				if not pos then
					continue
				end
				local delta = pos - origin
				if delta.Magnitude <= S.SonarRadius then
					local handler, targetNode = ShotNow.Find(inst)
					if handler and targetNode then
						ShotNow.Run(player, sonarGun, pos, function()
							handler.hit(player, targetNode, pos)
						end)
					else
						local eHum = inst:FindFirstChildOfClass("Humanoid")
						if eHum and eHum.Health > 0 then
							eHum:TakeDamage(S.SonarDamage or 55)
						end
					end
				end
			end
		end
		subSonarEvent:FireAllClients(b.model, origin, S.SonarRadius)
	end)
	Players.PlayerRemoving:Connect(function(p)
		subRiders[p] = nil
		lastSwap[p] = nil
		holdStart[p] = nil
		lastTry[p] = nil
		lastPick[p] = nil
		pickOf[p] = nil
		seen[p] = nil
		for _, b in boats do
			b.warned[p] = nil
		end
		task.delay(0.1, sync) -- their boat goes (after anyone aboard gets off)
	end)
	-- Studio tests only: ServerStorage.BoatDebug (BOAT_THEFT / BOAT_RETURN with one player).
	--   ("Fake", position, kind) -> boat model of a made-up other crew (CrewId "FAKE") at that spot
	--   ("Force", raft, kind, on, name?) a made-up crewmate (name, default "Test") keeps a boat of that kind on a raft
	--   ("Make", raft, kind, name?) the same, built now -> the model; ("Pick", player, kind) as Remotes.BoatPick
	--   ("Home", model) sends it home; ("Move", model, position, idleSeconds); ("Alarm", model, seconds); ("State", model)
	--   ("List") -> { {owner, kind, slot, hot} } of every boat out; ("Keep", model) the thief gets away now
	--   ("Steal", model, player) the alarm thief takes the wheel; ("Recover", model, player) their crew takes it back
	if RunService:IsStudio() then
		local debug = Instance.new("BindableFunction")
		debug.Name = "BoatDebug"
		debug.OnInvoke = function(command: string, a: any, b2: any, c: any, d: any): any
			if command == "Fake" then
				local raft = Instance.new("Model")
				raft.Name = "Raft_Fake"
				raft:SetAttribute("CrewId", "FAKE")
				local floor = part(raft, "0,0", Vector3.new(8, 1, 8), CFrame.new(a.X, SEA_Y - 0.4, a.Z), WOOD, Enum.Material.WoodPlanks)
				floor:SetAttribute("GridX", 0)
				floor:SetAttribute("GridZ", 0)
				raft.Parent = workspace
				local key = `Fake:{raft:GetFullName()}:{os.clock()}`
				fakes[key] = { raft = raft, kind = b2 }
				local made = make(key, nil, raft, b2) :: Boat
				made.model:SetAttribute("CrewId", "FAKE")
				return made.model
			elseif command == "Force" or command == "Make" then
				local name = (if command == "Force" then d else c) or "Test"
				local key = `{name}:{a:GetFullName()}`
				local on = command == "Make" or c
				if on then
					local old = boats[key]
					if old and old.kind ~= b2 then
						retire(old)
					end
					fakes[key] = { raft = a, kind = b2 }
				else
					fakes[key] = nil
				end
				sync()
				local made = boats[key]
				return if command == "Make" then (made and made.model) else true
			elseif command == "Pick" then
				lastPick[a] = 0
				onPick(a, b2)
				return a:GetAttribute("BoatPick")
			elseif command == "List" then
				local out = {}
				for key, bt in boats do
					table.insert(out, { owner = if typeof(key) == "string" then key elseif bt.owner then bt.owner.Name else "?", kind = bt.kind, slot = bt.slot, hot = bt.hot, doomed = bt.doomed })
				end
				return out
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
			elseif command == "Steal" then -- (model, player): the alarm went off and player took the wheel (as tryPick)
				local hum = b2.Character and b2.Character:FindFirstChildOfClass("Humanoid")
				boat.model:SetAttribute("AlarmUntil", workspace:GetServerTimeNow() + Config.BOAT_THEFT.AlarmSeconds)
				boat.model:SetAttribute("Thief", b2.UserId)
				boat.thief, boat.stolenLeftAt, boat.stolenAt, boat.stolenClock = b2, 0, boat.sim.pos, os.clock()
				if hum then
					boat.seat:Sit(hum)
				end
				return true
			elseif command == "Recover" then -- (model, player): player's crew picked their stolen boat back (as tryPick)
				if not boat.hot then
					return false
				end
				InventoryService.Add(b2, "LockPick", 1)
				recover(boat, b2)
				return true
			elseif command == "Keep" then
				if boat.thief then
					boat.stolenClock = -1e9
				end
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
	task.spawn(HeldPbr.PreloadAll) -- preload all 14 real Blender PBR tools/weapons (Net, Axe, Rod...) + 3 PBR boats for server & client previews
	task.spawn(HeldPbr.DressKit) -- the town kit's real looks (BuildingDressKit.client clones them)
	task.spawn(function()
		-- Load the real boat looks BEFORE the first sync builds any boat (boss 2026-12-14: "the boats are still the toy
		-- look": sync ran at once and built every dock boat with the old look while the PBR meshes were still loading,
		-- and a boat never swaps its look later). A failed load (asset still processing) retries a few times.
		for kind in (Config :: any).BOAT_PBR or {} do
			for _ = 1, 4 do
				if HeldPbr.Boat(kind) then
					break
				end
				HeldPbr.ForgetBoat(kind)
				task.wait(3)
			end
		end
		while true do
			sync()
			task.wait(2)
		end
	end)
end

return BoatService
