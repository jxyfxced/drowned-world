--!strict
-- The dinghy (brother A 2026-12-10: "also transportation"). Places are 200-800 studs from the raft and swimming
-- there is slow, so a crew can craft a Dinghy at the Workbench (Config.CRAFT_RECIPES): a little white boat with an
-- outboard motor from the drowned Sunny Bay marina (story.md "The dinghy"). While anyone on the crew has one in their
-- bag, the boat is moored at the raft's east edge.
--  * Press "Drive" (crew only): you sit in the driver's seat. W/S or the thumbstick = go/back, A/D = turn, jump = out.
--    A second seat takes a passenger.
--  * The server moves it (anchored, CFrame each Heartbeat from the VehicleSeat's Throttle/Steer): it stays on open water
--    (stops at land, buildings and rafts) and bobs on the waves.
--  * Left empty far away for BOAT_RETURN_SECONDS, it drifts home to its mooring.
-- Tunables: Config "-- Dinghy" (BOAT_*).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local Light = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Light"))
local DinghyLook = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("DinghyLook"))
local RaftService = require(script.Parent:WaitForChild("RaftService"))

local BoatService = {}

local SEA_Y = Config.RAFT_DECK_Y -- the terrain sea's top (it rounds up to the deck's middle)
local HULL_Y = SEA_Y + 0.35

type Boat = {
	raft: Model,
	model: Model,
	seat: VehicleSeat,
	yaw: number,
	pos: Vector3,
	speed: number,
	home: CFrame,
	idleSince: number,
}
local boats: { [Model]: Boat } = {}
local folder: Folder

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

-- Where the boat waits: off the raft's easternmost edge floor, bow pointing out to sea.
local function mooring(raft: Model): CFrame?
	local best: BasePart? = nil
	for _, p in Light.EdgePieces(raft) do
		if not best or p.Position.X > best.Position.X then
			best = p
		end
	end
	if not best then
		return nil
	end
	local at = Vector3.new(best.Position.X + best.Size.X / 2 + 4, HULL_Y, best.Position.Z)
	return CFrame.lookAt(at, at + Vector3.new(0, 0, -1))
end

-- A small white dinghy with a red stripe, two bench seats and an outboard motor. Built at the origin facing -Z.
local function build(raft: Model, home: CFrame): (Model, VehicleSeat)
	local m = Instance.new("Model")
	m.Name = "Dinghy"
	m:SetAttribute("Raft", raft.Name)
	local WHITE = Color3.fromRGB(245, 245, 240)
	local RED = Color3.fromRGB(220, 60, 50)
	local WOOD = Color3.fromRGB(150, 104, 64)
	local o = CFrame.new()
	local hull = part(m, "Hull", Vector3.new(4.4, 1.2, 7), o, WHITE)
	m.PrimaryPart = hull
	part(m, "Stripe", Vector3.new(4.5, 0.3, 7.05), o * CFrame.new(0, 0.3, 0), RED)
	part(m, "Floor", Vector3.new(3.6, 0.1, 6.4), o * CFrame.new(0, 0.62, 0), WOOD, Enum.Material.WoodPlanks)
	wedge(m, "Bow", Vector3.new(4.4, 1.2, 2.4), o * CFrame.new(0, 0, -4.7) * CFrame.Angles(0, math.pi, 0) * CFrame.Angles(0, 0, math.pi), WHITE)
	for _, x in { -2.15, 2.15 } do
		part(m, "Rail", Vector3.new(0.3, 0.4, 7), o * CFrame.new(x, 0.75, 0), WHITE)
	end
	part(m, "Bench", Vector3.new(3.6, 0.3, 1), o * CFrame.new(0, 0.9, -1.6), WOOD, Enum.Material.Wood)
	local seat = Instance.new("VehicleSeat")
	seat.Name = "DriverSeat"
	seat.Anchored = true
	seat.Size = Vector3.new(2, 0.4, 1.6)
	seat.CFrame = o * CFrame.new(0, 0.95, 1.9)
	seat.Color = WOOD
	seat.Material = Enum.Material.Wood
	seat.CanTouch = false -- no sitting by bumping into it: the Drive prompt seats you
	seat.HeadsUpDisplay = false
	seat.MaxSpeed = Config.BOAT_SPEED
	seat.Parent = m
	local back = Instance.new("Seat")
	back.Name = "PassengerSeat"
	back.Anchored = true
	back.Size = Vector3.new(2, 0.4, 1.4)
	back.CFrame = o * CFrame.new(0, 0.95, -1.6)
	back.Transparency = 1
	back.CanTouch = false
	back.Parent = m
	part(m, "Motor", Vector3.new(1, 1.4, 1), o * CFrame.new(0, 1.1, 3.8), Color3.fromRGB(40, 44, 52), Enum.Material.Metal)
	part(m, "MotorCap", Vector3.new(1.1, 0.4, 1.1), o * CFrame.new(0, 1.9, 3.8), RED)
	part(m, "Prop", Vector3.new(0.3, 1.4, 0.3), o * CFrame.new(0, -0.2, 3.8), Color3.fromRGB(70, 74, 80), Enum.Material.Metal)
	for _, p in m:GetDescendants() do
		if p:IsA("BasePart") then
			p.CanCollide = p == hull or p.Name == "Floor" or p.Name == "Rail"
			p.Massless = true
		end
	end
	-- prompts: Drive (driver seat) and Ride (passenger seat)
	local drive = Instance.new("ProximityPrompt")
	drive.Name = "DrivePrompt"
	drive.ActionText = "Drive"
	drive.ObjectText = "🚤 Dinghy"
	drive.HoldDuration = 0
	drive.MaxActivationDistance = 12
	drive.RequiresLineOfSight = false
	drive.Parent = seat
	local ride = drive:Clone()
	ride.Name = "RidePrompt"
	ride.ActionText = "Ride"
	ride.KeyboardKeyCode = Enum.KeyCode.R
	ride.Parent = back
	-- the wake behind the motor
	local wake = Instance.new("ParticleEmitter")
	wake.Name = "Wake"
	wake.Texture = "rbxasset://textures/particles/smoke_main.dds"
	wake.Color = ColorSequence.new(Color3.new(1, 1, 1))
	wake.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1.2), NumberSequenceKeypoint.new(1, 3) })
	wake.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.3), NumberSequenceKeypoint.new(1, 1) })
	wake.Lifetime = NumberRange.new(0.8, 1.4)
	wake.Speed = NumberRange.new(1, 3)
	wake.Rate = 0
	wake.Parent = m:FindFirstChild("Prop")
	m:PivotTo(home)
	m.Parent = folder
	DinghyLook.Dress(m) -- B-AI: Studio AI mesh skin (Config.BOAT_LOOK); the parts stay as collision
	return m, seat
end

local function crewHasBoat(raft: Model): boolean
	for _, p in Players:GetPlayers() do
		if RaftService.GetPlayRaft(p) == raft and ((p:GetAttribute("Item_Dinghy") :: number?) or 0) > 0 then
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

local function make(raft: Model)
	local home = mooring(raft)
	if not home then
		return
	end
	local model, seat = build(raft, home)
	local _, yaw, _ = home:ToOrientation()
	local b: Boat = { raft = raft, model = model, seat = seat, yaw = yaw, pos = home.Position, speed = 0, home = home, idleSince = os.clock() }
	boats[raft] = b
	local drive = seat:FindFirstChild("DrivePrompt") :: ProximityPrompt
	drive.Triggered:Connect(function(player)
		sitIn(player, seat, b)
	end)
	local back = model:FindFirstChild("PassengerSeat") :: Seat
	local ride = back:FindFirstChild("RidePrompt") :: ProximityPrompt
	ride.Triggered:Connect(function(player)
		sitIn(player, back, b)
	end)
	seat:GetPropertyChangedSignal("Occupant"):Connect(function()
		drive.Enabled = seat.Occupant == nil
		if seat.Occupant == nil then
			b.idleSince = os.clock()
		end
	end)
	back:GetPropertyChangedSignal("Occupant"):Connect(function()
		ride.Enabled = back.Occupant == nil
	end)
end

local function remove(raft: Model)
	local b = boats[raft]
	if b then
		b.model:Destroy()
		boats[raft] = nil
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
	ahead.FilterDescendantsInstances = skip
	ahead.IgnoreWater = true
	local hit = workspace:Raycast(from + Vector3.new(0, 1.2, 0), dir * dist, ahead)
	return hit ~= nil and hit.Instance.CanCollide
end

local function step(dt: number)
	local now = os.clock()
	for _, b in boats do
		local seat = b.seat
		local driving = seat.Occupant ~= nil
		local throttle = if driving then seat.ThrottleFloat else 0
		local steer = if driving then seat.SteerFloat else 0
		local target = throttle * (if throttle < 0 then Config.BOAT_SPEED * 0.4 else Config.BOAT_SPEED)
		local accel = if math.abs(target) > math.abs(b.speed) then Config.BOAT_ACCEL else Config.BOAT_ACCEL * 1.5
		b.speed += math.clamp(target - b.speed, -accel * dt, accel * dt)
		-- turning works best when moving (a little on the spot so you can line up)
		local turnRate = Config.BOAT_TURN * (0.35 + 0.65 * math.min(1, math.abs(b.speed) / Config.BOAT_SPEED))
		b.yaw -= steer * turnRate * dt * (if b.speed < -0.5 then -1 else 1)
		local look = Vector3.new(-math.sin(b.yaw), 0, -math.cos(b.yaw))
		local move = look * b.speed * dt
		if move.Magnitude > 0 then
			local bow = b.pos + look * (if b.speed >= 0 then 4.6 else -4.2)
			local next = b.pos + move
			if blocked(b, bow, if b.speed >= 0 then look else -look, move.Magnitude + 1.5) or not openWater(next + look * (if b.speed >= 0 then 4 else -4)) then
				b.speed = 0 -- bump: stop at land, buildings and rafts
			else
				b.pos = next
			end
		end
		-- empty and far from home for a while: drift back to the mooring
		if not driving and (b.pos - b.home.Position).Magnitude > 30 and now - b.idleSince > Config.BOAT_RETURN_SECONDS then
			local _, yaw, _ = b.home:ToOrientation()
			b.pos, b.yaw, b.speed = b.home.Position, yaw, 0
			b.idleSince = now
		end
		local bob = math.sin(now * 1.8 + b.pos.X * 0.05) * 0.12
		local roll = math.sin(now * 1.3) * 0.03 - steer * math.min(1, math.abs(b.speed) / Config.BOAT_SPEED) * 0.12
		local pitch = math.clamp(b.speed / Config.BOAT_SPEED, -1, 1) * 0.06
		b.model:PivotTo(CFrame.new(b.pos.X, HULL_Y + bob, b.pos.Z) * CFrame.Angles(0, b.yaw, 0) * CFrame.Angles(pitch, 0, roll))
		local wake = b.model:FindFirstChild("Wake", true) :: ParticleEmitter?
		if wake then
			wake.Rate = math.abs(b.speed) * 1.5
		end
	end
end

function BoatService.Get(raft: Model): Model?
	local b = boats[raft]
	return b and b.model
end

function BoatService.Init()
	folder = Instance.new("Folder")
	folder.Name = "Boats"
	folder.Parent = workspace
end

function BoatService.Start()
	RunService.Heartbeat:Connect(step)
	task.spawn(function()
		while true do
			local rafts = workspace:FindFirstChild("Rafts")
			for raft in boats do
				if not raft.Parent or not crewHasBoat(raft) then
					remove(raft)
				end
			end
			for _, raft in if rafts then rafts:GetChildren() else {} do
				if raft:IsA("Model") and not boats[raft] and raft:GetAttribute("OriginX") ~= nil and crewHasBoat(raft) then
					local ok, err = pcall(make, raft)
					if not ok then
						warn("BoatService:", err)
					end
				end
			end
			task.wait(2)
		end
	end)
end

return BoatService
