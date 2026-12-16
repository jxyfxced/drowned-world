--!strict
-- BoatView: makes the crew boats smooth on this screen (rework 2026-12-11, brother A: "movement, the boat itself, etc
-- everything is slop rn"). Before, the server moved the boats and every screen waited for it: the boat answered the
-- stick a moment late and stepped along at the network's pace.
--  * Your boat (you sit at its wheel): Shared.BoatSim runs here from your own stick every frame, so it answers at
--    once, and tells the server where it is 20 times a second (Remotes.BoatDrive; BoatService checks it). If the
--    server's boat ends up far from ours (it didn't take ours), we glide back to it.
--  * Everyone else's boat: glides toward where the server says it is (Remotes.BoatState) and where it's heading.
--  * Every boat: its look each frame (BoatSim.Pose: bob, nose up with speed, lean into turns), its propeller spins
--    with the throttle near the camera (BoatService addProp), wake and spray with speed and slide; a boost (model
--    attribute BoostUntil) spins the prop faster, throws more water and kicks the driver's view out; a splash on a
--    bump; riders lean into turns with the boat; your view widens a little with speed while you drive.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local BoatSim = require(Shared:WaitForChild("BoatSim"))
local WaterFx = require(script.Parent:WaitForChild("WaterFx"))
local HudBus = require(script.Parent:WaitForChild("HudBus"))

local player = Players.LocalPlayer
local H = Config.BOAT_HANDLING
local HULL_Y = Config.RAFT_DECK_Y + 0.35
local remotes = ReplicatedStorage:WaitForChild("Remotes")
local stateEvent = remotes:WaitForChild("BoatState") :: UnreliableRemoteEvent
local driveEvent = remotes:WaitForChild("BoatDrive") :: UnreliableRemoteEvent
local subSonarEvent = remotes:WaitForChild("SubSonar") :: RemoteEvent

type Snap = { pos: Vector3, yaw: number, vel: Vector3, yawRate: number, thr: number, steer: number, bumpAt: number, t: number, depth: number, diveRate: number }
type View = {
	model: Model,
	info: any,
	sim: BoatSim.State,
	snap: Snap?,
	pivot: CFrame?,
	hullCf: CFrame?,
	spin: number,
	spinRate: number,
	propAt: CFrame?, -- the propeller's spin axis from the pivot (model attribute PropAt), nil = no propeller
	propSpin: number,
	propNear: boolean,
	blur: BasePart?,
	blurT: number,
	hull: BasePart?,
	blades: { { part: BasePart, offset: CFrame } },
	welds: { [Weld]: CFrame },
	sentAt: number,
	lastBump: number,
	free: BoatSim.Free,
	wake: ParticleEmitter?,
	sprayL: ParticleEmitter?,
	sprayR: ParticleEmitter?,
	burst: ParticleEmitter?,
	mistL: ParticleEmitter?,
	mistR: ParticleEmitter?,
	jet: ParticleEmitter?,
	jetMist: ParticleEmitter?,
}
local views: { [Model]: View } = {}

local function viewOf(model: Model): View?
	local v = views[model]
	if v then
		return v
	end
	local info = Config.BOATS[model:GetAttribute("Boat") :: string]
	if not info or not model.PrimaryPart then
		return nil
	end
	local pivot = model:GetPivot()
	local _, yaw, _ = pivot:ToOrientation()
	local new: View = {
		model = model,
		info = info,
		sim = BoatSim.New(Vector3.new(pivot.X, 0, pivot.Z), yaw),
		snap = nil,
		pivot = nil,
		hullCf = nil,
		spin = 0,
		spinRate = 0,
		propAt = nil,
		propSpin = tonumber(model:GetAttribute("PropSpin")) or 30,
		propNear = false,
		blur = model:FindFirstChild("PropBlur") :: BasePart?,
		blurT = 1,
		hull = model.PrimaryPart,
		blades = {},
		welds = {},
		sentAt = 0,
		lastBump = 0,
		free = BoatSim.Free(model, HULL_Y - 0.35, nil),
		wake = model.PrimaryPart:FindFirstChild("Wake", true) :: ParticleEmitter?,
		sprayL = model.PrimaryPart:FindFirstChild("SprayL", true) :: ParticleEmitter?,
		sprayR = model.PrimaryPart:FindFirstChild("SprayR", true) :: ParticleEmitter?,
		burst = model.PrimaryPart:FindFirstChild("Splash", true) :: ParticleEmitter?,
		mistL = model.PrimaryPart:FindFirstChild("MistL", true) :: ParticleEmitter?,
		mistR = model.PrimaryPart:FindFirstChild("MistR", true) :: ParticleEmitter?,
		jet = model.PrimaryPart:FindFirstChild("Jet", true) :: ParticleEmitter?,
		jetMist = (model.PrimaryPart:FindFirstChild("JetMist", true) or model.PrimaryPart:FindFirstChild("FanMist", true)) :: ParticleEmitter?,
	}
	-- the propeller (BoatService addProp): blades, hub and blur turn round its axis
	local at = model:GetAttribute("PropAt")
	if typeof(at) == "Vector3" then
		local axis = CFrame.new(at)
		new.propAt = axis
		local axisWorld = pivot * axis
		for _, d in model:GetChildren() do
			if d:IsA("BasePart") and (d.Name == "Blade" or d.Name == "PropHub" or d.Name == "PropBlur") then
				table.insert(new.blades, { part = d, offset = axisWorld:ToObjectSpace(d.CFrame) })
			end
		end
	end
	views[model] = new
	model.Destroying:Connect(function()
		views[model] = nil
	end)
	return new
end

stateEvent.OnClientEvent:Connect(function(model: any, pos: any, yaw: any, vel: any, yawRate: any, thr: any, steer: any, bumpAt: any, t: any, depth: any, diveRate: any)
	if typeof(model) ~= "Instance" or not model:IsA("Model") or typeof(pos) ~= "Vector3" or typeof(vel) ~= "Vector3" then
		return
	end
	local v = viewOf(model)
	if not v then
		return
	end
	if typeof(t) ~= "number" or (v.snap and t <= v.snap.t) then
		return -- an older update that came late (they can swap order)
	end
	local d = if typeof(depth) == "number" and depth == depth then depth else 0
	local dr = if typeof(diveRate) == "number" and diveRate == diveRate then diveRate else 0
	local first = v.snap == nil
	v.snap = { pos = pos, yaw = yaw, vel = vel, yawRate = yawRate, thr = thr, steer = steer, bumpAt = bumpAt, t = t, depth = d, diveRate = dr }
	if first then -- first word from the server: start right there
		v.sim.pos, v.sim.yaw, v.sim.vel, v.sim.yawRate, v.sim.bumpAt, v.sim.depth, v.sim.diveRate = pos, yaw, vel, yawRate, bumpAt, d, dr
	end
end)

local function angleTo(from: number, to: number): number
	return (to - from + math.pi) % (2 * math.pi) - math.pi
end

local function myDriverSeat(): VehicleSeat?
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local seat = hum and hum.SeatPart
	if seat and seat:IsA("VehicleSeat") and seat.Name == "DriverSeat" and seat.Parent and seat.Parent:GetAttribute("Boat") then
		return seat
	end
	return nil
end

local function splash(v: View, speedFrac: number)
	-- one crisp splash at the nose (drops + foam ring; a hard crash wets the riders' screens). The boat's own
	-- burst emitter is not used as well, or a bump would throw two sets of drops.
	local at = v.burst and v.burst.Parent
	if at and at:IsA("Attachment") then
		WaterFx.Splash(at.WorldPosition, speedFrac, true) -- a boat: the only splash that wets the screen
	elseif v.burst then
		v.burst:Emit(math.floor(8 + 32 * speedFrac))
	end
end

-- Put the boat where its look is, the propeller at its spin (only near the camera: far props just ride along).
local function place(v: View)
	local cf = v.pivot :: CFrame
	v.model:PivotTo(cf)
	local axis = v.propAt
	if axis and v.propNear then
		local turned = cf * axis * CFrame.Angles(0, 0, v.spin)
		for _, bl in v.blades do
			bl.part.CFrame = turned * bl.offset
		end
	end
	v.hullCf = if v.hull then v.hull.CFrame else nil
end

-- Is this boat boosting right now? (server time; the driver's own press sets it on this screen at once)
local function boosting(v: View, now: number): boolean
	local untilT = v.model:GetAttribute("BoostUntil")
	return typeof(untilT) == "number" and now < untilT
end

local camera = workspace.CurrentCamera
local baseFov: number? = nil

local function stepView(v: View, dt: number, now: number, mine: VehicleSeat?)
	local sim, info, snap = v.sim, v.info, v.snap
	local boost = boosting(v, now)
	local B = Config.BOAT_BOOST
	if mine then
		-- my boat: run it from my own stick right away
		local diveIn = if info.Submersible then (HudBus.GetState("SubDive") :: number?) or 0 else 0
		local _, _, _, impact = BoatSim.Step(sim, info, mine.ThrottleFloat, mine.SteerFloat, dt, v.free, if boost then B.SpeedMult else 1, diveIn)
		if info.Submersible then
			sim.depth = BoatSim.ClampDepth(sim.pos, sim.depth, HULL_Y - 0.35)
			v.model:SetAttribute("SubDepth", sim.depth)
		end
		if impact > 0 and now - sim.bumpAt > 0.3 then
			sim.bumpAt = now
			splash(v, math.clamp(impact / info.Speed, 0, 1))
		end
		if snap then
			-- the server didn't take ours (far off): glide back to the server's boat
			local target = snap.pos + snap.vel * math.clamp(now - snap.t, 0, 0.3)
			local gap = Vector3.new(target.X - sim.pos.X, 0, target.Z - sim.pos.Z)
			if gap.Magnitude > H.SnapDistance then
				sim.pos += gap * math.min(1, dt * 8)
				sim.yaw += angleTo(sim.yaw, snap.yaw) * math.min(1, dt * 8)
				sim.vel = sim.vel:Lerp(snap.vel, math.min(1, dt * 8))
			end
			if info.Submersible and math.abs(snap.depth - sim.depth) > 3.5 then
				sim.depth += (snap.depth - sim.depth) * math.min(1, dt * 8)
			end
		end
		if now - v.sentAt >= 1 / H.SendHz then
			v.sentAt = now
			driveEvent:FireServer(v.model, sim.pos, sim.yaw, sim.vel, sim.yawRate, now, sim.depth, sim.diveRate)
		end
	elseif snap then
		-- someone else's (or nobody's) boat: glide toward where the server has it and where it's heading
		local target = snap.pos + snap.vel * math.clamp(now - snap.t, 0, 0.3)
		local k = math.min(1, dt * 10)
		local gap = Vector3.new(target.X - sim.pos.X, 0, target.Z - sim.pos.Z)
		if gap.Magnitude > 40 then
			sim.pos = Vector3.new(target.X, 0, target.Z)
		else
			sim.pos += gap * k
		end
		sim.yaw += angleTo(sim.yaw, snap.yaw + snap.yawRate * math.clamp(now - snap.t, 0, 0.3)) * k
		sim.vel = sim.vel:Lerp(snap.vel, k)
		sim.yawRate += (snap.yawRate - sim.yawRate) * k
		sim.thr += (snap.thr - sim.thr) * k
		sim.steer += (snap.steer - sim.steer) * k
		sim.depth += (snap.depth - sim.depth) * k
		sim.diveRate += (snap.diveRate - sim.diveRate) * k
		if snap.bumpAt > v.lastBump then
			if v.lastBump > 0 then
				splash(v, math.clamp(sim.vel.Magnitude / info.Speed, 0, 1))
			end
			v.lastBump = snap.bumpAt
		end
		sim.bumpAt = snap.bumpAt
		local look, right = BoatSim.Look(sim.yaw)
		local speedFrac = math.clamp(math.abs(sim.vel:Dot(look)) / info.Speed, 0, 1)
		local wantRoll = sim.yawRate * speedFrac * H.LeanTurn + sim.vel:Dot(right) / info.Speed * H.LeanSlide
		sim.roll += (wantRoll - sim.roll) * math.min(1, dt * 4)
	end
	-- the look
	local pose = BoatSim.Pose(sim, info, now, HULL_Y)
	v.pivot = pose
	-- the propeller follows the throttle: spins up quickly, winds down slowly to a stop; faster in a boost
	local wantSpin = math.abs(sim.thr) * v.propSpin * (if boost then B.SpinMult else 1)
	local ease = if wantSpin > v.spinRate then 3 else 1.1
	v.spinRate += (wantSpin - v.spinRate) * math.min(1, dt * ease)
	if v.spinRate < 0.05 and wantSpin == 0 then
		v.spinRate = 0
	end
	v.spin = (v.spin + v.spinRate * dt) % (2 * math.pi)
	v.propNear = v.propAt ~= nil and (pose.Position - camera.CFrame.Position).Magnitude < Config.BOAT_PROP_VIEW_DISTANCE
	local blur = v.blur
	if blur and v.propNear then
		-- a fast prop reads as a faint disc (cartoon motion blur)
		local t = 1 - 0.3 * math.clamp((v.spinRate / v.propSpin - 0.35) / 0.65, 0, 1.3)
		if math.abs(t - v.blurT) > 0.02 then
			v.blurT = t
			blur.Transparency = t
		end
	end
	place(v)
	local look, right = BoatSim.Look(sim.yaw)
	local fwd = sim.vel:Dot(look)
	local side = sim.vel:Dot(right)
	local speedFrac = math.clamp(math.abs(fwd) / info.Speed, 0, 1)
	local surfaceMult = if info.Submersible and sim.depth < -2 then 0 else 1
	if v.wake then
		v.wake.Rate = sim.vel.Magnitude * 1.5 * surfaceMult
	end
	local fast = math.max(0, speedFrac - Config.BOAT_SPRAY_FRACTION) / (1 - Config.BOAT_SPRAY_FRACTION) * surfaceMult
	if boost then
		fast *= B.SprayMult -- the burst throws much more water
	end
	local slide = math.clamp(math.abs(side) / 6, 0, 1)
	if v.sprayL and v.sprayR then
		v.sprayL.Rate = fast * 45 + (if side < 0 then slide * 60 else 0)
		v.sprayR.Rate = fast * 45 + (if side > 0 then slide * 60 else 0)
	end
	-- a light haze off the bow once it goes fast; half as much in Lite mode (phones)
	local lite = if workspace:GetAttribute("LiteMode") then 0.5 else 1
	if v.mistL and v.mistR then
		v.mistL.Rate = (fast * 10 + (if side < 0 then slide * 8 else 0)) * lite
		v.mistR.Rate = (fast * 10 + (if side > 0 then slide * 8 else 0)) * lite
	end
	-- water pushed out the back: grows with the throttle and the speed (the jet ski's rooster tail, the airboat's fan)
	local push = math.clamp(math.max(sim.thr, 0), 0, 1) * (0.35 + 0.65 * speedFrac) * (if boost then B.SprayMult else 1)
	if v.jet then
		v.jet.Rate = push * 90 * lite
	end
	if v.jetMist then
		v.jetMist.Rate = push * 14 * lite
	end
	-- riders lean into the turn with the boat, and sit back a little as it speeds up
	for _, s in v.model:GetChildren() do
		if s:IsA("Seat") or s:IsA("VehicleSeat") then
			local weld = s:FindFirstChild("SeatWeld") :: Weld?
			if weld and weld:IsA("Weld") then
				local base = v.welds[weld]
				if not base then
					base = weld.C0
					v.welds[weld] = base
					weld.Destroying:Connect(function()
						v.welds[weld] = nil
					end)
				end
				local push = math.clamp(sim.thr - speedFrac, 0, 1)
				weld.C0 = base * CFrame.Angles(push * 0.12, 0, math.clamp(sim.roll * 1.6, -0.3, 0.3))
			end
		end
	end
	-- my view widens a little with speed, and kicks out quickly for a boost
	if mine then
		baseFov = baseFov or camera.FieldOfView
		local want = (baseFov :: number) + speedFrac * 9 + (if boost then B.FovKick else 0)
		camera.FieldOfView += (want - camera.FieldOfView) * math.min(1, dt * (if boost then 8 else 3))
	end
end

RunService.PreSimulation:Connect(function(dt: number)
	local now = workspace:GetServerTimeNow()
	local mine = myDriverSeat()
	local myBoat = mine and mine.Parent :: Model?
	local boats = workspace:FindFirstChild("Boats")
	if not boats then
		return
	end
	for _, m in boats:GetChildren() do
		if m:IsA("Model") and m:GetAttribute("Boat") then
			local v = viewOf(m)
			if v then
				-- far away and resting: no need to bob it every frame (phones)
				local far = v.pivot ~= nil and m ~= myBoat and (v.pivot.Position - camera.CFrame.Position).Magnitude > 500
				local snap = v.snap
				local resting = snap == nil
					or (snap.vel.Magnitude < 0.05 and v.sim.vel.Magnitude < 0.05
						and (Vector3.new(snap.pos.X, 0, snap.pos.Z) - Vector3.new(v.sim.pos.X, 0, v.sim.pos.Z)).Magnitude < 1)
				if not (far and resting) then
					stepView(v, dt, now, if m == myBoat then mine else nil)
				end
			end
		end
	end
	if not mine and baseFov then
		camera.FieldOfView = baseFov :: number
		baseFov = nil
	end
end)

-- The server's own (slower) copy may land between our steps: put the look back before the frame is drawn, in a
-- fixed slot just before the camera moves (so the camera follows our boat, not the server's copy).
RunService:BindToRenderStep("BoatViewRestore", Enum.RenderPriority.Camera.Value - 1, function()
	for _, v in views do
		if v.hull and v.pivot and v.model.Parent and v.hull.CFrame ~= v.hullCf then
			place(v)
		end
	end
end)

-- Glowing cyan expanding sonar ring VFX (+ sunken chest highlights) or Claw grab burst
subSonarEvent.OnClientEvent:Connect(function(_model: any, origin: any, radius: any, mode: any)
	if typeof(origin) ~= "Vector3" then
		return
	end
	local tweenService = game:GetService("TweenService")
	local r = if typeof(radius) == "number" and radius == radius then math.clamp(radius, 8, 120) else 65
	if mode == "Claw" then
		local grabRing = Instance.new("Part")
		grabRing.Name = "SubClawVfx"
		grabRing.Shape = Enum.PartType.Cylinder
		grabRing.Anchored = true
		grabRing.CanCollide = false
		grabRing.CanQuery = false
		grabRing.CanTouch = false
		grabRing.Material = Enum.Material.Neon
		grabRing.Color = Color3.fromRGB(110, 255, 200)
		grabRing.Transparency = 0.25
		grabRing.Size = Vector3.new(0.8, 4, 4)
		grabRing.CFrame = CFrame.new(origin) * CFrame.Angles(0, 0, math.rad(90))
		grabRing.Parent = workspace
		local tw = tweenService:Create(grabRing, TweenInfo.new(0.35, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			Size = Vector3.new(0.4, r * 2, r * 2),
			Transparency = 1,
		})
		tw:Play()
		tw.Completed:Once(function()
			grabRing:Destroy()
		end)
		return
	end

	-- Highlight nearby unopened sunken chests/safes for SonarScanSeconds
	local scanSec = (Config.SALVAGE_SUB and Config.SALVAGE_SUB.SonarScanSeconds) or 8
	local chests = workspace:FindFirstChild("Chests")
	if chests then
		for _, chest in chests:GetChildren() do
			if chest:IsA("Model") and chest:GetAttribute("Open") ~= true then
				local pos = chest:GetPivot().Position
				if (pos - origin).Magnitude <= r then
					local old = chest:FindFirstChild("SonarScanHighlight")
					if old then
						old:Destroy()
					end
					local hl = Instance.new("Highlight")
					hl.Name = "SonarScanHighlight"
					hl.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
					hl.FillColor = Color3.fromRGB(64, 238, 255)
					hl.FillTransparency = 0.55
					hl.OutlineColor = Color3.fromRGB(200, 255, 255)
					hl.OutlineTransparency = 0
					hl.Adornee = chest
					hl.Parent = chest
					task.delay(scanSec, function()
						if hl.Parent then
							hl:Destroy()
						end
					end)
				end
			end
		end
	end

	local ring = Instance.new("Part")
	ring.Name = "SubSonarRingVfx"
	ring.Shape = Enum.PartType.Cylinder
	ring.Anchored = true
	ring.CanCollide = false
	ring.CanQuery = false
	ring.CanTouch = false
	ring.Material = Enum.Material.Neon
	ring.Color = Color3.fromRGB(64, 238, 255)
	ring.Transparency = 0.25
	ring.Size = Vector3.new(1.4, 6, 6)
	ring.CFrame = CFrame.new(origin) * CFrame.Angles(0, 0, math.rad(90))
	ring.Parent = workspace

	local dome = Instance.new("Part")
	dome.Name = "SubSonarPulseVfx"
	dome.Shape = Enum.PartType.Ball
	dome.Anchored = true
	dome.CanCollide = false
	dome.CanQuery = false
	dome.CanTouch = false
	dome.Material = Enum.Material.ForceField
	dome.Color = Color3.fromRGB(80, 245, 255)
	dome.Transparency = 0.55
	dome.Size = Vector3.new(6, 6, 6)
	dome.CFrame = CFrame.new(origin)
	dome.Parent = workspace

	local light = Instance.new("PointLight")
	light.Color = Color3.fromRGB(70, 240, 255)
	light.Range = 40
	light.Brightness = 4
	light.Parent = ring

	local ping = Instance.new("Sound")
	ping.SoundId = "rbxassetid://7743999789"
	ping.Volume = 0.75
	ping.PlaybackSpeed = 0.72
	ping.RollOffMaxDistance = r * 2.5
	ping.Parent = ring
	ping:Play()

	local info = TweenInfo.new(0.85, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	local twRing = tweenService:Create(ring, info, {
		Size = Vector3.new(0.6, r * 2, r * 2),
		Transparency = 1,
	})
	local twDome = tweenService:Create(dome, info, {
		Size = Vector3.new(r * 1.8, r * 1.8, r * 1.8),
		Transparency = 1,
	})
	tweenService:Create(light, info, { Brightness = 0 }):Play()
	twRing:Play()
	twDome:Play()
	twRing.Completed:Once(function()
		ring:Destroy()
		dome:Destroy()
	end)
end)
