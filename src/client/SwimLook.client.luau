--!strict
-- Swimmers look like they are IN the water (boss 2026-12-13: "actually looking like in water"), and getting off a
-- boat never drops you through it (boss phone test 2026-12-13: "outer space or keep falling").
--   * Foam: everyone swimming at the top near your camera gets a soft foam ring round the body (sits on the water,
--     breathes with the bob) and little ripples that open out behind them, more often while swimming (a wake).
--     Config.SWIM Foam*. Looks only; Dive.client holds the body at the right height (SWIM.SurfaceSink).
--   * Boat exit guard (your own body): for PLAYER_SAFETY.ExitCheck seconds after you leave a boat seat, if you are
--     inside the boat's hull you are lifted onto its top, and you can't be thrown faster than MaxExitSpeed (an
--     anchored hull pushing a body out can fling it into the sky or down through the sea floor).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config")) :: any
local WaterFx = require(script.Parent:WaitForChild("WaterFx")) :: any
local HudBus = require(script.Parent:WaitForChild("HudBus"))

local S = Config.SWIM
local P = Config.PLAYER_SAFETY
local SURFACE = Config.RAFT_DECK_Y + Config.WATER_SURFACE_OFFSET
local RING_PIC = Config.WATER_FX.Pictures.Ring
local player = Players.LocalPlayer

-- Foam rings ----------------------------------------------------------------------------------------------------------
local folder = Instance.new("Folder")
folder.Name = "SwimFoam"
folder.Parent = workspace

type Foam = { part: Part, decal: Decal, nextRipple: number, phase: number, top: number, topAt: number }
local foams: { [Model]: Foam } = {}

local function newFoam(): Foam
	local part = Instance.new("Part")
	part.Name = "Foam"
	part.Anchored, part.CanCollide, part.CanQuery, part.CanTouch, part.CastShadow = true, false, false, false, false
	part.Transparency = 1
	part.Size = Vector3.new(S.FoamRing, 0.05, S.FoamRing)
	part.Parent = folder
	local d = Instance.new("Decal")
	d.Texture = RING_PIC
	d.Face = Enum.NormalId.Top
	d.Transparency = 0.45
	d.Parent = part
	return { part = part, decal = d, nextRipple = 0, phase = math.random() * 6.28, top = SURFACE, topAt = 0 }
end

local function dropFoam(m: Model)
	local f = foams[m]
	if f then
		f.part:Destroy()
		foams[m] = nil
	end
end

-- At the top of open water: the body's middle a little under the sea line and nothing solid under the feet.
local function atTop(root: BasePart): boolean
	local y = root.Position.Y
	return y < SURFACE + 1.2 and y > SURFACE - 3.2
end

local foamAt = 0
local swimmers: { [Model]: BasePart } = {}

-- Boat exit guard -------------------------------------------------------------------------------------------------
local exitBoat: Model? = nil
local exitUntil = 0
local exitParams = RaycastParams.new()
exitParams.FilterType = Enum.RaycastFilterType.Include

local function watchSeat(character: Model)
	local hum = character:WaitForChild("Humanoid", 10) :: Humanoid?
	if not hum then
		return
	end
	local h = hum :: Humanoid
	local lastBoat: Model? = nil
	h:GetPropertyChangedSignal("SeatPart"):Connect(function()
		local seat = h.SeatPart
		local boat = seat and seat.Parent
		if boat and boat:IsA("Model") and boat:GetAttribute("Boat") ~= nil then
			lastBoat = boat
		elseif not seat and lastBoat then
			exitBoat = lastBoat
			exitUntil = os.clock() + P.ExitCheck
			lastBoat = nil
		end
	end)
end
player.CharacterAdded:Connect(watchSeat)
if player.Character then
	task.spawn(watchSeat, player.Character)
end

local function guardExit(now: number)
	local boat = exitBoat
	if not boat then
		return
	end
	local character = player.Character
	local hum = character and character:FindFirstChildOfClass("Humanoid")
	local root = hum and hum.RootPart
	if now > exitUntil or not boat.Parent or not hum or not root or hum.SeatPart ~= nil then
		exitBoat = nil
		return
	end
	-- never flung away: cap the speed
	local v = root.AssemblyLinearVelocity
	if v.Magnitude > P.MaxExitSpeed then
		root.AssemblyLinearVelocity = v.Unit * P.MaxExitSpeed
	end
	-- inside the hull? (the boat is under the middle of the body, its top higher than the feet): stand on its top
	exitParams.FilterDescendantsInstances = { boat }
	local feet = root.Position.Y - hum.HipHeight - root.Size.Y / 2
	local hit = workspace:Raycast(root.Position + Vector3.new(0, 12, 0), Vector3.new(0, -14, 0), exitParams)
	if hit and hit.Normal.Y > 0.6 and hit.Position.Y > feet + 0.4 then
		local standY = hit.Position.Y + hum.HipHeight + root.Size.Y / 2 + 0.1
		root.CFrame = root.CFrame.Rotation + Vector3.new(root.Position.X, standY, root.Position.Z)
		root.AssemblyLinearVelocity = Vector3.new(v.X, 0, v.Z) * 0.3
	end
end

-- Camera over the waves: while you swim at the top, the camera never sits in the water line (half in, half out
-- looked like the map glitching on phones). Runs right after Roblox's camera each frame.
local camTop = SURFACE
local camTopAt = 0
RunService:BindToRenderStep("SwimCamAboveWater", Enum.RenderPriority.Camera.Value + 1, function()
	local cam = workspace.CurrentCamera
	if not cam or cam.CameraType ~= Enum.CameraType.Custom then
		return
	end
	if HudBus.GetState("Swimming") ~= true or HudBus.GetState("SwimDeep") == true or HudBus.GetState("ClimbOut") == true then
		return
	end
	local now = os.clock()
	local p = cam.CFrame.Position
	if now >= camTopAt then
		camTopAt = now + 0.3
		camTop = WaterFx.Top(p) or SURFACE
	end
	local want = camTop + S.CamAbove
	if p.Y < want and p.Y > camTop - 3 then
		cam.CFrame = cam.CFrame + Vector3.new(0, want - p.Y, 0)
	end
end)

-- The loop --------------------------------------------------------------------------------------------------------
RunService.Heartbeat:Connect(function(dt: number)
	local now = os.clock()
	guardExit(now)
	local cam = workspace.CurrentCamera
	if not cam then
		return
	end
	-- who is swimming at the top near the camera (a few times a second)
	if now >= foamAt then
		foamAt = now + 0.2
		table.clear(swimmers)
		local camPos = cam.CFrame.Position
		for _, p in Players:GetPlayers() do
			local ch = p.Character
			local hum = ch and ch:FindFirstChildOfClass("Humanoid")
			local root = hum and hum.RootPart
			if ch and hum and root and hum.Health > 0 and hum.SeatPart == nil and atTop(root)
				and hum.FloorMaterial ~= Enum.Material.Sand and (root.Position - camPos).Magnitude < S.FoamDistance
				and (p ~= player or hum:GetState() == Enum.HumanoidStateType.Swimming or root.Position.Y < SURFACE - 0.6) then
				swimmers[ch] = root
			end
		end
		for m in foams do
			if not swimmers[m] then
				dropFoam(m)
			end
		end
	end
	for m, root in swimmers do
		if not root.Parent then
			dropFoam(m)
			continue
		end
		local f = foams[m]
		if not f then
			f = newFoam()
			foams[m] = f
		end
		local foam = f :: Foam
		local pos = root.Position
		local v = root.AssemblyLinearVelocity
		local flat = Vector3.new(v.X, 0, v.Z)
		local speed = flat.Magnitude
		local breathe = 1 + math.sin(now * 2.2 + foam.phase) * 0.06 + math.min(speed / 40, 0.25)
		local size = S.FoamRing * breathe
		foam.part.Size = Vector3.new(size, 0.05, size)
		if now >= foam.topAt then
			foam.topAt = now + 0.5
			foam.top = WaterFx.Top(pos) or SURFACE
		end
		foam.part.CFrame = CFrame.new(pos.X, foam.top + 0.12, pos.Z) * CFrame.Angles(0, now * 0.3 + foam.phase, 0)
		foam.decal.Transparency = 0.4 + math.sin(now * 1.7 + foam.phase) * 0.08
		if now >= foam.nextRipple then
			local moving = speed > 3
			foam.nextRipple = now + 1 / (if moving then S.FoamRateMoving else S.FoamRate)
			local behind = if moving then pos - flat.Unit * 1.5 else pos
			WaterFx.Ripple(Vector3.new(behind.X, foam.top, behind.Z), if moving then 5 else 4)
		end
	end
end)
