--!strict
-- The looks of SeaEventsMoreService's 7 events, drawn on this screen (the server decides every hit and reward; the
-- cues and words are in SeaEvents.client). Nothing here is trusted by the server.
--   LightFlyover the Deep Lights saucer (Studio AI pieces, CreatureParts.Saucer: the rim spins) on the path the server
--                checks (SeaPaths.Flyover), its cyan beam and the glowing ring on the deck/water under it.
--                ("Lift", seconds): you float up in the beam, then drop. A 🏠 hint says to hide under a roof.
--   Waterspout   a twisting funnel of spray (rings + junk orbiting up it) on SeaPaths.Spout; ("Toss", away) throws
--                you; ("Fling", from, to) junk arcs out of it.
--   TollBoat     their lamp's fan of light sweeps the water (SeaPaths.LampDir; red when it is on you);
--                ("Throw", from, to, s): a bottle arcs over and a red ring shows where it lands first; ("Splat", at).
--   PowerBack    a far town's lights flicker on in the east (glowing dots, a soft glow and a tall light where it is).
--   ParadeFloat  its music from the old speaker, balloons bob; ("Pop", at, color) confetti.
--   ("Orb", from, to) deep glass arcs down from the saucer; ("Paid", at), ("Thanks", at), ("Caught", at), ("Radio", at).
-- One Heartbeat loop, connected only while something here moves. LiteMode draws about half.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local SeaPaths = require(Shared:WaitForChild("SeaPaths"))
local CreatureParts = require(Shared:WaitForChild("Rigs"):WaitForChild("CreatureParts")) :: any
local Audio = require(script.Parent:WaitForChild("Audio")) :: any
local EdgeWarn = require(script.Parent:WaitForChild("EdgeWarn"))

local player = Players.LocalPlayer
local remote = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("RandomEvent") :: RemoteEvent

local E = Config.EVENTS :: any
local SURFACE = Config.RAFT_DECK_Y + Config.WATER_SURFACE_OFFSET
local CYAN = Color3.fromRGB(120, 240, 255)
local LAMP = Color3.fromRGB(255, 230, 140)
local DANGER = Color3.fromRGB(255, 80, 60)
local CONFETTI = {
	Color3.fromRGB(255, 80, 120), Color3.fromRGB(255, 205, 60), Color3.fromRGB(80, 200, 255),
	Color3.fromRGB(140, 230, 120), Color3.fromRGB(190, 120, 255),
}
local MOVING = { LightFlyover = true, Waterspout = true, TollBoat = true, PowerBack = true, ParadeFloat = true }

local function lite(): boolean
	return workspace:GetAttribute("LiteMode") == true
end

local function myRaftName(): string
	local leaderId = player:GetAttribute("CrewLeaderId")
	return `Raft_{if typeof(leaderId) == "number" then leaderId else player.UserId}`
end

local function myRoot(): BasePart?
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	return if root and root:IsA("BasePart") then root else nil
end

local function myHum(): Humanoid?
	return player.Character and player.Character:FindFirstChildOfClass("Humanoid")
end

-- An event model of my raft in workspace.RandomEvents: the "EventSpot" marker of a kind, or a model by name.
local function eventThing(name: string, kind: string?): Instance?
	local folder = workspace:FindFirstChild("RandomEvents")
	if not folder then
		return nil
	end
	local raftName = myRaftName()
	for _, child in folder:GetChildren() do
		if child.Name == name and child:GetAttribute("RaftName") == raftName and (kind == nil or child:GetAttribute("Kind") == kind) then
			return child
		end
	end
	return nil
end

local function look(name: string, size: Vector3, color: Color3, material: Enum.Material, transparency: number?): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = true, false, false, false, false
	p.Size = size
	p.Color = color
	p.Material = material
	p.Transparency = transparency or 0
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	return p
end

local function burst(at: Vector3, colors: { Color3 }, count: number, texture: string?)
	local p = look("Burst", Vector3.one, Color3.new(1, 1, 1), Enum.Material.SmoothPlastic, 1)
	p.Position = at
	local e = Instance.new("ParticleEmitter")
	e.Texture = texture or "rbxasset://textures/particles/sparkles_main.dds"
	local keys = {}
	for i, c in colors do
		table.insert(keys, ColorSequenceKeypoint.new(if #colors == 1 then 0 else (i - 1) / (#colors - 1), c))
	end
	if #keys == 1 then
		table.insert(keys, ColorSequenceKeypoint.new(1, colors[1]))
	end
	e.Color = ColorSequence.new(keys)
	e.LightEmission = 0.5
	e.Size = NumberSequence.new(0.5, 0.2)
	e.Lifetime = NumberRange.new(0.8, 1.4)
	e.Speed = NumberRange.new(8, 16)
	e.SpreadAngle = Vector2.new(180, 180)
	e.Acceleration = Vector3.new(0, -14, 0)
	e.RotSpeed = NumberRange.new(-300, 300)
	e.Rate = 0
	e.Parent = p
	p.Parent = workspace
	e:Emit(if lite() then math.ceil(count / 2) else count)
	task.delay(2, function()
		p:Destroy()
	end)
end

local function shake(power: number)
	local camera = workspace.CurrentCamera
	if not camera then
		return
	end
	local start = os.clock()
	local conn: RBXScriptConnection
	conn = RunService.RenderStepped:Connect(function()
		local t = os.clock() - start
		if t > 0.5 then
			conn:Disconnect()
			return
		end
		local k = (0.5 - t) * power
		camera.CFrame *= CFrame.Angles(math.rad((math.random() - 0.5) * k * 6), 0, math.rad((math.random() - 0.5) * k * 6))
	end)
end

-- Things that fly in an arc (bottles, junk, deep glass), and the red "it lands here" rings -------------------------

type Flyer = { part: BasePart, from: Vector3, to: Vector3, t0: number, dur: number, arc: number, spin: number, ring: BasePart? }
local flyers: { Flyer } = {}

local function fly(part: BasePart, from: Vector3, to: Vector3, dur: number, arc: number, ring: BasePart?)
	part.CFrame = CFrame.new(from)
	part.Parent = workspace
	if ring then
		ring.Parent = workspace
	end
	table.insert(flyers, { part = part, from = from, to = to, t0 = os.clock(), dur = math.max(0.2, dur), arc = arc, spin = math.random() * 6, ring = ring })
end

-- The saucer -----------------------------------------------------------------------------------------------------------

type Saucer = { parts: { BasePart }, offs: { CFrame }, rim: number, beam: Part, ring: Part, cfs: { CFrame }, spot: Instance, beamOn: boolean }
local saucer: Saucer? = nil
local hinted = false

local function buildSaucer(spot: Instance): Saucer
	local body = CreatureParts.Saucer
	local k = 26 / body.Size.X -- a 26-stud saucer
	local folder = Instance.new("Folder")
	folder.Name = "EventSaucer"
	local parts: { BasePart } = {}
	local offs: { CFrame } = {}
	local rim = 0
	for _, piece in body.Parts do
		local p = look("Saucer_" .. piece.Name, piece.Size * k, Color3.new(1, 1, 1), Enum.Material.SmoothPlastic)
		local m = Instance.new("SpecialMesh")
		m.MeshType = Enum.MeshType.FileMesh
		m.MeshId = piece.Mesh
		m.TextureId = piece.Tex
		m.Scale = Vector3.one * k
		m.Parent = p
		p.Parent = folder
		table.insert(parts, p)
		table.insert(offs, CFrame.new(piece.At * k))
		if piece.Name == "rim" then
			rim = #parts
		elseif piece.Name == "hatch" then
			local light = Instance.new("PointLight")
			light.Color = CYAN
			light.Range = 30
			light.Brightness = 2
			light.Parent = p
		end
	end
	local beam = look("SaucerBeam", Vector3.new(10, 1, 1), CYAN, Enum.Material.Neon, 1)
	beam.Shape = Enum.PartType.Cylinder
	beam.Parent = folder
	local ring = look("SaucerRing", Vector3.new(0.3, 1, 1), CYAN, Enum.Material.Neon, 1)
	ring.Shape = Enum.PartType.Cylinder
	ring.Parent = folder
	table.insert(parts, beam)
	table.insert(offs, CFrame.identity)
	table.insert(parts, ring)
	table.insert(offs, CFrame.identity)
	folder.Parent = workspace
	return { parts = parts, offs = offs, rim = rim, beam = beam, ring = ring, cfs = {}, spot = spot, beamOn = false }
end

local function clearSaucer()
	if saucer then
		local folder = saucer.parts[1].Parent
		if folder then
			folder:Destroy()
		end
		saucer = nil
	end
end

local function stepSaucer(now: number, serverNow: number)
	if not saucer then
		local spot = eventThing("EventSpot", "LightFlyover")
		if not spot or typeof(spot:GetAttribute("T0")) ~= "number" then
			return
		end
		saucer = buildSaucer(spot)
	end
	local s = saucer :: Saucer
	if not s.spot.Parent then
		clearSaucer()
		return
	end
	local at, beamOn = SeaPaths.Flyover(s.spot, serverNow)
	local radius = E.LightFlyover.BeamRadius
	local tilt = CFrame.Angles(math.sin(now * 0.9) * 0.08, 0, math.cos(now * 0.7) * 0.08)
	local base = CFrame.new(at) * tilt
	for i, p in s.parts do
		if p == s.beam then
			local h = at.Y - SURFACE
			s.cfs[i] = CFrame.new(at.X, SURFACE + h / 2, at.Z) * CFrame.Angles(0, 0, math.rad(90))
			if beamOn ~= s.beamOn then
				p.Size = Vector3.new(h, radius * 2, radius * 2)
			end
		elseif p == s.ring then
			s.cfs[i] = CFrame.new(at.X, SURFACE + 0.6, at.Z) * CFrame.Angles(0, 0, math.rad(90))
			if beamOn ~= s.beamOn then
				p.Size = Vector3.new(0.3, radius * 2, radius * 2)
			end
		elseif i == s.rim then
			s.cfs[i] = base * s.offs[i] * CFrame.Angles(0, now * 2.5, 0)
		else
			s.cfs[i] = base * s.offs[i]
		end
	end
	workspace:BulkMoveTo(s.parts, s.cfs, Enum.BulkMoveMode.FireCFrameChanged)
	if beamOn ~= s.beamOn then
		s.beamOn = beamOn
		s.beam.Transparency = if beamOn then 0.78 else 1
		s.ring.Transparency = if beamOn then 0.35 else 1
		if beamOn then
			Audio.Play("Whoosh", at, 0.6)
			if not hinted then
				hinted = true
				EdgeWarn.Show("SeaHide", { icon = "🏠", color = CYAN, word = "Hide under roof!", topIfLost = true, seconds = 5, pulse = CYAN })
			end
		end
	end
end

-- The waterspout -------------------------------------------------------------------------------------------------------

type Spout = { parts: { BasePart }, cfs: { CFrame }, rings: number, spot: Instance, spray: Part }
local spout: Spout? = nil
local nextRoar = 0

local function buildSpout(spot: Instance): Spout
	local folder = Instance.new("Folder")
	folder.Name = "EventSpout"
	local parts: { BasePart } = {}
	local rings = if lite() then 7 else 12
	local h = spot:GetAttribute("H")
	local height = if typeof(h) == "number" then h else 80
	for i = 1, rings do
		local k = (i - 1) / (rings - 1)
		local r = 3 + k * k * 15
		local p = look("SpoutRing", Vector3.new(height / rings * 1.25, r * 2, r * 2), Color3.fromRGB(200, 230, 250), Enum.Material.SmoothPlastic, 0.35 + k * 0.3)
		p.Shape = Enum.PartType.Cylinder
		p.Parent = folder
		table.insert(parts, p)
	end
	local cloud = look("SpoutCloud", Vector3.new(6, 70, 70), Color3.fromRGB(95, 105, 125), Enum.Material.SmoothPlastic, 0.25)
	cloud.Shape = Enum.PartType.Cylinder
	cloud.Parent = folder
	table.insert(parts, cloud)
	-- junk whirling up it
	local junk = if lite() then 4 else 8
	for i = 1, junk do
		local p = look("SpoutJunk", if i % 2 == 0 then Vector3.new(4, 0.4, 1) else Vector3.new(1.4, 1.4, 1.4),
			if i % 3 == 0 then Color3.fromRGB(80, 170, 230) else Color3.fromRGB(170, 120, 80), if i % 2 == 0 then Enum.Material.WoodPlanks else Enum.Material.SmoothPlastic)
		p.Parent = folder
		table.insert(parts, p)
	end
	local spray = look("SpoutSpray", Vector3.new(20, 1, 20), Color3.new(1, 1, 1), Enum.Material.SmoothPlastic, 1)
	local e = Instance.new("ParticleEmitter")
	e.Texture = "rbxasset://textures/particles/smoke_main.dds"
	e.Color = ColorSequence.new(Color3.fromRGB(235, 245, 255))
	e.Transparency = NumberSequence.new(0.3, 1)
	e.Size = NumberSequence.new(3, 9)
	e.Lifetime = NumberRange.new(1, 1.8)
	e.Speed = NumberRange.new(8, 14)
	e.SpreadAngle = Vector2.new(60, 60)
	e.EmissionDirection = Enum.NormalId.Top
	e.Rate = if lite() then 8 else 18
	e.Parent = spray
	spray.Parent = folder
	table.insert(parts, spray)
	folder.Parent = workspace
	Audio.Play("Thunder", nil, 0.8)
	return { parts = parts, cfs = {}, rings = rings, spot = spot, spray = spray }
end

local function clearSpout()
	if spout then
		local folder = spout.parts[1].Parent
		if folder then
			folder:Destroy()
		end
		spout = nil
	end
end

-- Where the funnel is at height y over its foot (it sways and bends more the higher it goes).
local function bend(y: number, height: number, now: number): Vector3
	local k = y / height
	return Vector3.new(math.sin(now * 1.3 + k * 2) * k * k * 9, y, math.cos(now * 1.1 + k * 2) * k * k * 9)
end

local function stepSpout(now: number, serverNow: number)
	if not spout then
		local spot = eventThing("EventSpot", "Waterspout")
		if not spot or typeof(spot:GetAttribute("T0")) ~= "number" then
			return
		end
		spout = buildSpout(spot)
	end
	local s = spout :: Spout
	if not s.spot.Parent then
		clearSpout()
		return
	end
	local foot = SeaPaths.Spout(s.spot, serverNow)
	local h = s.spot:GetAttribute("H")
	local height = if typeof(h) == "number" then h else 80
	local n = 0
	-- the funnel: each ring a little further over as it goes up (it sways and bends)
	for i = 1, s.rings do
		n += 1
		local y = (i - 0.5) / s.rings * height
		s.cfs[n] = CFrame.new(foot + bend(y, height, now)) * CFrame.Angles(0, now * 3 + i, math.rad(90))
	end
	n += 1
	s.cfs[n] = CFrame.new(foot + bend(height, height, now) + Vector3.new(0, 3, 0)) * CFrame.Angles(0, 0, math.rad(90))
	local junk = #s.parts - s.rings - 2
	for i = 1, junk do
		n += 1
		local k = ((now * 0.18 + i / junk) % 1)
		local y = k * height * 0.9
		local a = now * 4 + i * 2.1
		local r = 3 + k * k * 15 + 2
		s.cfs[n] = CFrame.new(foot + bend(y, height, now) + Vector3.new(math.cos(a) * r, 0, math.sin(a) * r)) * CFrame.Angles(a, a * 1.3, 0)
	end
	n += 1
	s.cfs[n] = CFrame.new(foot + Vector3.new(0, 0.5, 0))
	workspace:BulkMoveTo(s.parts, s.cfs, Enum.BulkMoveMode.FireCFrameChanged)
	local root = myRoot()
	if root and now >= nextRoar and (root.Position - foot).Magnitude < 160 then
		nextRoar = now + 2.4
		Audio.Play("Whoosh", foot + Vector3.new(0, 10, 0), 0.5 + math.random() * 0.15)
	end
end

-- The toll boat's lamp -------------------------------------------------------------------------------------------------

type Fan = { parts: { BasePart }, cfs: { CFrame }, boat: Model, hot: boolean }
local fan: Fan? = nil

local function clearFan()
	if fan then
		local folder = fan.parts[1].Parent
		if folder then
			folder:Destroy()
		end
		fan = nil
	end
end

local function stepFan(serverNow: number)
	if not fan then
		local boat = eventThing("TollBoat")
		if not (boat and boat:IsA("Model")) or boat:GetAttribute("LampOn") ~= true then
			return
		end
		local folder = Instance.new("Folder")
		folder.Name = "EventLampFan"
		local parts: { BasePart } = {}
		for _ = 1, if lite() then 5 else 7 do
			local p = look("LampRay", Vector3.new(1.6, 0.2, 1), LAMP, Enum.Material.Neon, 0.6)
			p.Parent = folder
			table.insert(parts, p)
		end
		folder.Parent = workspace
		fan = { parts = parts, cfs = {}, boat = boat :: Model, hot = false }
	end
	local f = fan :: Fan
	local lampFound = f.boat:FindFirstChild("Lamp")
	if not f.boat.Parent or f.boat:GetAttribute("LampOn") ~= true or not (lampFound and lampFound:IsA("BasePart")) then
		clearFan()
		return
	end
	local lampPart = lampFound :: BasePart
	local range = f.boat:GetAttribute("LampRange")
	local half = f.boat:GetAttribute("LampHalfAngle")
	local R = if typeof(range) == "number" then range else 40
	local H = if typeof(half) == "number" then half else 0.45
	local dir = SeaPaths.LampDir(f.boat, serverNow)
	local from = Vector3.new(lampPart.Position.X, SURFACE + 0.4, lampPart.Position.Z)
	-- the lamp itself turns with its light
	lampPart.CFrame = CFrame.lookAt(lampPart.Position, lampPart.Position + dir - Vector3.new(0, 0.3, 0))
	local count = #f.parts
	for i, p in f.parts do
		local a = -H + (i - 1) / math.max(1, count - 1) * H * 2
		local c, s = math.cos(a), math.sin(a)
		local d = Vector3.new(dir.X * c + dir.Z * s, 0, -dir.X * s + dir.Z * c)
		if p.Size.Z ~= R then
			p.Size = Vector3.new(1.6, 0.2, R)
		end
		f.cfs[i] = CFrame.lookAt(from + d * R / 2, from + d * R)
	end
	workspace:BulkMoveTo(f.parts, f.cfs, Enum.BulkMoveMode.FireCFrameChanged)
	-- red while it is on me (the same test the server makes)
	local root = myRoot()
	local hot = false
	if root then
		local v = Vector3.new(root.Position.X - lampPart.Position.X, 0, root.Position.Z - lampPart.Position.Z)
		hot = v.Magnitude > 2 and v.Magnitude <= R and v.Unit:Dot(dir) >= math.cos(H) and root.Position.Y > SURFACE - 3
	end
	if hot ~= f.hot then
		f.hot = hot
		for _, p in f.parts do
			p.Color = if hot then DANGER else LAMP
		end
		if hot then
			Audio.Play("Alarm", root and root.Position, 1.4)
		end
	end
end

-- The far town's lights ------------------------------------------------------------------------------------------------

type Town = { anchor: Part, dots: { { frame: Frame, onAt: number, flick: number } }, glow: Frame, beacon: Frame, born: number }
local town: Town? = nil

local function billboard(anchor: Part, at: Vector3, size: Vector2): (BillboardGui, Frame)
	local a = Instance.new("Attachment")
	a.Position = at
	a.Parent = anchor
	local g = Instance.new("BillboardGui")
	g.Size = UDim2.fromScale(size.X, size.Y) -- scale = studs
	g.LightInfluence = 0
	g.Adornee = a
	local f = Instance.new("Frame")
	f.Size = UDim2.fromScale(1, 1)
	f.BorderSizePixel = 0
	f.BackgroundTransparency = 1
	f.Parent = g
	g.Parent = a
	return g, f
end

local function buildTown(spot: BasePart): Town
	local dx, dz = spot:GetAttribute("DX"), spot:GetAttribute("DZ")
	local east = Vector3.new(if typeof(dx) == "number" then dx else 1, 0, if typeof(dz) == "number" then dz else 0)
	local far = spot:GetAttribute("Far")
	local anchor = look("EventTown", Vector3.one, Color3.new(1, 1, 1), Enum.Material.SmoothPlastic, 1)
	anchor.CFrame = CFrame.new(Vector3.new(spot.Position.X, SURFACE, spot.Position.Z) + east * (if typeof(far) == "number" then far else 0))
	anchor.Parent = workspace
	local side = Vector3.new(-east.Z, 0, east.X)
	local w = spot:GetAttribute("Width")
	local width = if typeof(w) == "number" then w else 300
	local l = spot:GetAttribute("Lights")
	local count = if typeof(l) == "number" then l else 30
	if lite() then
		count = math.ceil(count / 2)
	end
	-- a soft glow over the whole town
	local _, glow = billboard(anchor, Vector3.new(0, 30, 0), Vector2.new(width * 1.3, 90))
	glow.BackgroundColor3 = LAMP
	local grad = Instance.new("UIGradient")
	grad.Rotation = 90
	grad.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.7, 0.55), NumberSequenceKeypoint.new(1, 0.85),
	})
	grad.Parent = glow
	Instance.new("UICorner", glow).CornerRadius = UDim.new(0.5, 0)
	-- the window lights: rows of buildings, taller in the middle
	local dots = {}
	local t = os.clock()
	for i = 1, count do
		local x = (math.random() - 0.5) * width
		local tall = 70 * (1 - math.abs(x) / width) + 10
		local y = 6 + math.random() * tall
		local _, f = billboard(anchor, side * x + east * (math.random() - 0.5) * 60 + Vector3.new(0, y, 0), Vector2.new(13, 13))
		f.BackgroundColor3 = if math.random() < 0.8 then LAMP else Color3.fromRGB(255, 255, 240)
		Instance.new("UICorner", f).CornerRadius = UDim.new(0.5, 0)
		table.insert(dots, { frame = f, onAt = t + 1 + math.random() * 7, flick = 0 })
	end
	-- the tall light that says "there"
	local _, beacon = billboard(anchor, Vector3.new(0, 160, 0), Vector2.new(22, 320))
	beacon.BackgroundColor3 = Color3.fromRGB(255, 245, 200)
	local bg = Instance.new("UIGradient")
	bg.Rotation = 90
	bg.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(1, 0.3) })
	bg.Parent = beacon
	Instance.new("UICorner", beacon).CornerRadius = UDim.new(0.5, 0)
	return { anchor = anchor, dots = dots, glow = glow, beacon = beacon, born = t }
end

local function clearTown()
	if town then
		town.anchor:Destroy()
		town = nil
	end
end

local function stepTown(now: number)
	if not town then
		local spot = eventThing("EventSpot", "PowerBack")
		if not (spot and spot:IsA("BasePart")) then
			return
		end
		town = buildTown(spot :: BasePart)
	end
	local t = town :: Town
	for _, d in t.dots do
		if now >= d.onAt then
			-- flickers a few times, then stays on (a lamp coming back)
			local since = now - d.onAt
			d.frame.BackgroundTransparency = if since < 1.2 and math.sin(since * 40 + d.onAt) > 0.2 then 0.9 else 0.05
		end
	end
	local k = math.clamp((now - t.born) / 6, 0, 1)
	t.glow.BackgroundTransparency = 1 - k * (0.6 + math.sin(now * 2) * 0.05)
	t.beacon.BackgroundTransparency = 1 - k * 0.8
end

-- The parade float -----------------------------------------------------------------------------------------------------

type Parade = { float: Model, music: Sound?, balloons: { BasePart }, base: { CFrame }, cfs: { CFrame }, nextScan: number }
local parade: Parade? = nil

local function clearParade()
	if parade then
		local music = parade.music
		if music then
			TweenService:Create(music, TweenInfo.new(2), { Volume = 0 }):Play()
			task.delay(2.1, function()
				music:Destroy()
			end)
		end
		parade = nil
	end
end

local function stepParade(now: number)
	if not parade then
		local float = eventThing("ParadeFloat")
		if not (float and float:IsA("Model")) then
			return
		end
		local p: Parade = { float = float :: Model, music = nil, balloons = {}, base = {}, cfs = {}, nextScan = 0 }
		local speaker = float:FindFirstChild("Speaker")
		local P = E.ParadeFloat
		if speaker and speaker:IsA("BasePart") and typeof(P.Music) == "string" then
			local s = Instance.new("Sound")
			s.Name = "EventParadeMusic"
			s.SoundId = P.Music
			s.Looped = true
			s.Volume = 0
			s.RollOffMaxDistance = 260
			s.RollOffMinDistance = 30
			s.Parent = speaker
			s:Play()
			TweenService:Create(s, TweenInfo.new(3), { Volume = P.MusicVolume or 0.5 }):Play()
			p.music = s
		end
		parade = p
	end
	local p = parade :: Parade
	if not p.float.Parent then
		clearParade()
		return
	end
	if now >= p.nextScan then
		-- the balloons appear once it stops, and go one by one as they pop
		p.nextScan = now + 1
		table.clear(p.balloons)
		table.clear(p.base)
		table.clear(p.cfs)
		for _, b in p.float:GetChildren() do
			if b.Name == "Balloon" and b:IsA("BasePart") then
				local home = b:GetAttribute("Home")
				if typeof(home) ~= "CFrame" then
					home = b.CFrame
					b:SetAttribute("Home", home)
				end
				table.insert(p.balloons, b)
				table.insert(p.base, home :: CFrame)
			end
		end
	end
	for i, b in p.balloons do
		local ph = i * 1.7
		p.cfs[i] = p.base[i] * CFrame.new(math.sin(now * 0.8 + ph) * 0.4, math.sin(now * 1.3 + ph) * 0.6, 0)
	end
	if #p.balloons > 0 then
		workspace:BulkMoveTo(p.balloons, p.cfs, Enum.BulkMoveMode.FireCFrameChanged)
	end
end

-- The one loop -----------------------------------------------------------------------------------------------------------

local current: string? = nil
local loop: RBXScriptConnection? = nil
local lift: { untilAt: number }? = nil

local function stepFlyers(now: number)
	for i = #flyers, 1, -1 do
		local f = flyers[i]
		local k = (now - f.t0) / f.dur
		if k >= 1 or not f.part.Parent then
			f.part:Destroy()
			if f.ring then
				f.ring:Destroy()
			end
			table.remove(flyers, i)
		else
			local p = f.from:Lerp(f.to, k) + Vector3.new(0, math.sin(k * math.pi) * f.arc, 0)
			f.part.CFrame = CFrame.new(p) * CFrame.Angles(now * 6 + f.spin, now * 4, 0)
			if f.ring then
				local pulse = 0.25 + 0.2 * math.sin(now * 14)
				f.ring.Transparency = pulse
			end
		end
	end
end

local function step(_dt: number)
	local now = os.clock()
	local serverNow = workspace:GetServerTimeNow()
	if current == "LightFlyover" then
		stepSaucer(now, serverNow)
	elseif current == "Waterspout" then
		stepSpout(now, serverNow)
	elseif current == "TollBoat" then
		stepFan(serverNow)
	elseif current == "PowerBack" then
		stepTown(now)
	elseif current == "ParadeFloat" then
		stepParade(now)
	end
	if #flyers > 0 then
		stepFlyers(now)
	end
	local l = lift
	if l then
		local root = myRoot()
		if now >= l.untilAt or not root then
			lift = nil
		else
			local v = root.AssemblyLinearVelocity
			root.AssemblyLinearVelocity = Vector3.new(v.X * 0.9, 7, v.Z * 0.9)
		end
	end
	if not current and #flyers == 0 and not lift and loop then
		loop:Disconnect()
		loop = nil
	end
end

local function ensureLoop()
	if not loop then
		loop = RunService.Heartbeat:Connect(step)
	end
end

local function applyKind()
	local kind = player:GetAttribute("ActiveEvent")
	local k = if typeof(kind) == "string" and MOVING[kind] then kind else nil
	if k == current then
		return
	end
	clearSaucer()
	clearSpout()
	clearFan()
	clearTown()
	clearParade()
	hinted = false
	current = k
	if k then
		ensureLoop()
	end
end

-- Messages ---------------------------------------------------------------------------------------------------------------

local function arcPiece(name: string, size: Vector3, color: Color3, material: Enum.Material): Part
	local p = look(name, size, color, material)
	return p
end

remote.OnClientEvent:Connect(function(action: any, a: any, b: any, c: any)
	if action == "Throw" and typeof(a) == "Vector3" and typeof(b) == "Vector3" then
		local seconds = if typeof(c) == "number" then c else 1
		local bottle = arcPiece("EventBottle", Vector3.new(0.6, 1.4, 0.6), Color3.fromRGB(90, 190, 110), Enum.Material.Glass)
		bottle.Transparency = 0.2
		local ring = look("EventTarget", Vector3.new(0.2, 9, 9), DANGER, Enum.Material.Neon, 0.3)
		ring.Shape = Enum.PartType.Cylinder
		ring.CFrame = CFrame.new(b.X, math.max(b.Y, SURFACE) + 0.3, b.Z) * CFrame.Angles(0, 0, math.rad(90))
		fly(bottle, a, b, seconds, 8, ring)
		Audio.Play("Swoosh", a, 1.2)
	elseif action == "Splat" and typeof(a) == "Vector3" then
		burst(a + Vector3.new(0, 1, 0), { Color3.fromRGB(200, 240, 255), Color3.fromRGB(90, 190, 110) }, 14)
		Audio.Play("GlassBreak", a)
		Audio.Play("Splash", a, 1.2)
	elseif action == "Fling" and typeof(a) == "Vector3" and typeof(b) == "Vector3" then
		local plank = arcPiece("EventJunk", Vector3.new(3.5, 0.4, 1), Color3.fromRGB(170, 120, 80), Enum.Material.WoodPlanks)
		fly(plank, a, b, 1.3, 18)
		task.delay(1.3, function()
			Audio.Play("Splash", b, 1.1)
		end)
	elseif action == "Orb" and typeof(a) == "Vector3" and typeof(b) == "Vector3" then
		local orb = arcPiece("EventOrb", Vector3.new(1.6, 1.6, 1.6), CYAN, Enum.Material.Neon)
		orb.Shape = Enum.PartType.Ball
		fly(orb, a, b, 1.5, 6)
		Audio.Play("Sparkle", a, 0.8)
	elseif action == "Lift" and typeof(a) == "number" then
		local hum = myHum()
		if hum and hum.SeatPart == nil then
			lift = { untilAt = os.clock() + math.clamp(a, 0.5, 4) }
			hum:ChangeState(Enum.HumanoidStateType.Freefall)
		end
		EdgeWarn.Pulse(CYAN, 2)
		Audio.Play("Whoosh", nil, 1.3)
	elseif action == "Caught" and typeof(a) == "Vector3" then
		burst(a, { CYAN, Color3.new(1, 1, 1) }, 12)
		Audio.Play("Sparkle", a, 0.6)
	elseif action == "Toss" and typeof(a) == "Vector3" then
		local root, hum = myRoot(), myHum()
		if Config.PLAYER_KNOCKBACK and root and hum and hum.SeatPart == nil then -- off: the spout only hurts
			hum:ChangeState(Enum.HumanoidStateType.Freefall)
			root.AssemblyLinearVelocity = a * 45 + Vector3.new(0, 55, 0)
		end
		EdgeWarn.Pulse(Color3.fromRGB(170, 220, 255), 1)
		shake(0.8)
		Audio.Play("Splash", root and root.Position, 0.8)
	elseif action == "Pop" and typeof(a) == "Vector3" then
		local color = if typeof(b) == "Color3" then b else CONFETTI[1]
		burst(a, { color, CONFETTI[2], CONFETTI[3], CONFETTI[4] }, 24)
		Audio.Play("Plop", a, 1.8)
		Audio.Play("Sparkle", a, 1.2)
	elseif action == "Paid" and typeof(a) == "Vector3" then
		Audio.Play("Purchase", a)
		Audio.Play("Bell", a, 1.3)
	elseif action == "Thanks" and typeof(a) == "Vector3" then
		burst(a + Vector3.new(0, 2, 0), { Color3.fromRGB(255, 220, 120), Color3.fromRGB(120, 230, 150) }, 16)
		Audio.Play("Revive", a)
	elseif action == "Radio" then
		local at = if typeof(a) == "Vector3" then a else nil
		Audio.Play("RadioStatic", at, 0.9)
		task.delay(1.4, function()
			Audio.Play("RadioStatic", at, 1.15)
		end)
	else
		return
	end
	ensureLoop()
end)

player:GetAttributeChangedSignal("ActiveEvent"):Connect(applyKind)
applyKind()
