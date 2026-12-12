--!strict
-- The newer random events, drawn on this screen (SeaEventsService decides everything; RandomEvent.client still draws
-- Fog / Storm / Tanker). Icon-first: each event is a glowing EdgeWarn cue (icon + at most 2 words) that points at the
-- spot when the event has one, plus a sound; no text in the middle of the screen.
--   LowTide    cue to the risen things (they are server parts).
--   ColdSnap   a chilly blue tint, slow snowflakes, breath puffs from everyone near, a ❄️ over each stiff iguana,
--              and the cue points at the nearest one.
--   DriftHouse cue to the house; creaks and bubbles when it sinks.
--   RadioCall  radio static from the raft, then the cue points at the stranded helper.
--   JellyBloom the jellies' bells pulse as they swim; a sting flashes pink at the screen edge.
--   Gulls      a flock of gulls (Studio AI gull mesh, Config.BIRD_LOOKS.Gull) circles the spot and calls.
--   OilSlick   cue to the slick's buoy; lighting it makes a big fireball (scorch-red edge when it was too close).
-- Remotes.RandomEvent (server -> client): ("Warn", kind), ("Start", kind, seconds), ("End", kind),
--   ("Reward", items, at), ("Sting", at), ("Flash", at, radius, safe), ("Need", item), ("Sink", at).
-- One Heartbeat loop, connected only while something here moves (gulls, puffs, jellies). LiteMode halves it.

local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local Audio = require(script.Parent:WaitForChild("Audio")) :: any
local EdgeWarn = require(script.Parent:WaitForChild("EdgeWarn"))
local ItemPop = require(script.Parent:WaitForChild("ItemPop")) :: any
local ItemInfo = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("ItemInfo")) :: any

local player = Players.LocalPlayer
local remote = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("RandomEvent") :: RemoteEvent

local E = Config.EVENTS :: any -- mixed tables (loot lists): read loosely
local SURFACE = Config.RAFT_DECK_Y + Config.WATER_SURFACE_OFFSET

-- icon, glow colour, sound when it shows, at most 2 small words; danger = a "keep away" cue, not a "go here" one.
-- The last 7 are SeaEventsMoreService's (their looks are drawn in SeaEventsMore.client).
local LOOK: { [string]: { icon: string, color: Color3, sound: string?, word: string, danger: boolean? } } = {
	LowTide = { icon = "🏖️", color = Color3.fromRGB(255, 215, 120), sound = "Splash", word = "Low tide!" },
	ColdSnap = { icon = "❄️", color = Color3.fromRGB(150, 210, 255), sound = "Exhale", word = "So cold!" },
	DriftHouse = { icon = "🏠", color = Color3.fromRGB(255, 190, 120), sound = "Creak", word = "A house!" },
	RadioCall = { icon = "📻", color = Color3.fromRGB(120, 255, 160), sound = "RadioStatic", word = "Help call!" },
	JellyBloom = { icon = "✨", color = Color3.fromRGB(255, 120, 220), sound = "Sparkle", word = "Jellyfish!" },
	Gulls = { icon = "🐦", color = Color3.fromRGB(255, 255, 255), sound = "Gull", word = "Look there!" },
	OilSlick = { icon = "🛢️", color = Color3.fromRGB(150, 110, 220), sound = "Bubbles", word = "Oil spill!" },
	DropGoneWrong = { icon = "📦", color = Color3.fromRGB(255, 170, 80), sound = "Whoosh", word = "Blown away!" },
	TollBoat = { icon = "🚧", color = Color3.fromRGB(255, 205, 60), sound = "ShipHorn", word = "Toll boat!" },
	LightFlyover = { icon = "🛸", color = Color3.fromRGB(120, 240, 255), sound = "Alarm", word = "Hide!", danger = true },
	Waterspout = { icon = "🌀", color = Color3.fromRGB(170, 220, 255), sound = "Thunder", word = "Stay away!", danger = true },
	PowerBack = { icon = "💡", color = Color3.fromRGB(255, 230, 140), sound = "RadioStatic", word = "Lights!" },
	LouStuck = { icon = "👋", color = Color3.fromRGB(120, 230, 150), sound = "Gasp", word = "Help Lou!" },
	ParadeFloat = { icon = "🎈", color = Color3.fromRGB(255, 120, 180), sound = "Bell", word = "Parade!" },
}

local function lite(): boolean
	return workspace:GetAttribute("LiteMode") == true
end

local function myRaftName(): string
	local leaderId = player:GetAttribute("CrewLeaderId")
	return `Raft_{if typeof(leaderId) == "number" then leaderId else player.UserId}`
end

local function myRaft(): Model?
	local rafts = workspace:FindFirstChild("Rafts")
	local raft = rafts and rafts:FindFirstChild(myRaftName())
	return if raft and raft:IsA("Model") then raft else nil
end

local function raftCore(): Vector3?
	local raft = myRaft()
	local x, z = raft and raft:GetAttribute("OriginX"), raft and raft:GetAttribute("OriginZ")
	if typeof(x) == "number" and typeof(z) == "number" then
		return Vector3.new(x, SURFACE, z)
	end
	return nil
end

local function myRoot(): BasePart?
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	return if root and root:IsA("BasePart") then root else nil
end

-- The event's spot (SeaEventsService "EventSpot" part) for my raft.
local function spotOf(kind: string): Vector3?
	local folder = workspace:FindFirstChild("RandomEvents")
	if not folder then
		return nil
	end
	local name = myRaftName()
	for _, child in folder:GetChildren() do
		if child.Name == "EventSpot" and child:IsA("BasePart") and child:GetAttribute("Kind") == kind
			and child:GetAttribute("RaftName") == name then
			return child.Position
		end
	end
	return nil
end

-- Cold snap: the nearest stiff iguana, else the iced roof.
local function nearestColdIguana(): Vector3?
	local folder = workspace:FindFirstChild("Iguanas")
	local root = myRoot()
	local best: Vector3?, bestD = nil, math.huge
	if folder and root then
		for _, m in folder:GetChildren() do
			if m:IsA("Model") and m:GetAttribute("Cold") == true then
				local p = m:GetPivot().Position
				local d = (p - root.Position).Magnitude
				if d < bestD and d < 260 then
					best, bestD = p, d
				end
			end
		end
	end
	return best or spotOf("ColdSnap")
end

local function cue(kind: string, seconds: number, fresh: boolean)
	local look = LOOK[kind]
	if not look then
		return
	end
	local located = kind ~= "JellyBloom"
	local guide = located and look.danger ~= true
	EdgeWarn.Show("SeaEvent", {
		icon = look.icon,
		color = look.color,
		at = if kind == "ColdSnap" then nearestColdIguana elseif located then function(): Vector3?
			return spotOf(kind)
		end else nil,
		topIfLost = true,
		guide = guide,
		near = if guide then 14 else nil,
		word = if fresh then look.word else nil,
		pulse = if fresh then look.color else nil,
		sound = if fresh then look.sound else nil,
		seconds = seconds,
	})
end

-- Visuals --------------------------------------------------------------------------------------------------------------

local current: string? = nil
local tint: ColorCorrectionEffect? = nil
local snow: Part? = nil
local gulls: { { parts: { BasePart }, offs: { CFrame }, hinge: { CFrame }, phase: number, r: number, h: number, speed: number } } = {}
local gullParts: { BasePart } = {} -- every gull part in step order (body, left wing, right wing per gull)
local gullCfs: { CFrame } = {} -- reused each frame for BulkMoveTo (no new tables per frame)
local gullFolder: Folder? = nil
local puffs: { [Model]: ParticleEmitter } = {}
local frost: { [Model]: BillboardGui } = {}
local jellies: { { mesh: SpecialMesh, base: Vector3, phase: number } } = {}
local loop: RBXScriptConnection? = nil
local nextScan = 0
local nextPuff = 0
local nextCall = 0

local function meshPart(id: string, tex: string, size: Vector3, k: number): Part
	local p = Instance.new("Part")
	p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = true, false, false, false, false
	p.Size = size * k
	local m = Instance.new("SpecialMesh")
	m.MeshType = Enum.MeshType.FileMesh
	m.MeshId = "rbxassetid://" .. id
	m.TextureId = "rbxassetid://" .. tex
	m.Scale = Vector3.one * k -- wanted size / piece size
	m.Parent = p
	return p
end

local function buildGulls()
	local look = (Config.BIRD_LOOKS :: any).Gull
	if not look then
		return
	end
	local folder = Instance.new("Folder")
	folder.Name = "EventGulls"
	local n = if lite() then math.max(2, math.floor(E.Gulls.Birds / 2)) else E.Gulls.Birds
	local k = look.Scale * 0.9
	for i = 1, n do
		local body = meshPart(look.Body[1], look.Body[2], look.Body[3], k)
		local parts: { BasePart } = { body }
		local offs: { CFrame } = { CFrame.identity }
		local hinge: { CFrame } = { CFrame.identity }
		for side, info in { look.L, look.R } do
			local w = meshPart(info[1], info[2], info[3], k)
			local off = info[4] * k
			local s = if side == 1 then -1 else 1
			local h = Vector3.new(off.X - s * w.Size.X / 2, off.Y - w.Size.Y / 2, off.Z)
			table.insert(parts, w)
			table.insert(hinge, CFrame.new(h))
			table.insert(offs, CFrame.new(off - h))
		end
		for _, p in parts do
			p.Parent = folder
			table.insert(gullParts, p)
		end
		table.insert(gulls, { parts = parts, offs = offs, hinge = hinge, phase = i / n * math.pi * 2, r = 12 + (i % 3) * 5, h = 16 + (i % 4) * 4, speed = 0.45 + (i % 2) * 0.12 })
	end
	folder.Parent = workspace
	gullFolder = folder
end

local function clearGulls()
	if gullFolder then
		gullFolder:Destroy()
		gullFolder = nil
	end
	gullParts = {}
	gullCfs = {}
	gulls = {}
end

local function startSnow()
	local p = Instance.new("Part")
	p.Name = "EventSnow"
	p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch = true, false, false, false
	p.Transparency = 1
	p.Size = Vector3.new(70, 1, 70)
	local e = Instance.new("ParticleEmitter")
	e.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	e.Color = ColorSequence.new(Color3.fromRGB(240, 250, 255))
	e.LightEmission = 0.3
	e.Size = NumberSequence.new(0.25)
	e.Transparency = NumberSequence.new(0.2)
	e.Rate = if lite() then 15 else 35
	e.Lifetime = NumberRange.new(5, 7)
	e.Speed = NumberRange.new(4, 6)
	e.SpreadAngle = Vector2.new(25, 25)
	e.RotSpeed = NumberRange.new(-60, 60)
	e.EmissionDirection = Enum.NormalId.Bottom
	e.Parent = p
	p.Parent = workspace
	snow = p
	local cc = Instance.new("ColorCorrectionEffect")
	cc.Name = "EventColdTint"
	cc.Parent = Lighting
	tint = cc
	TweenService:Create(cc, TweenInfo.new(4), { TintColor = Color3.fromRGB(205, 228, 255), Saturation = -0.12, Brightness = 0.03 }):Play()
end

local function puffOn(model: Model): ParticleEmitter?
	local head = model:FindFirstChild("Head")
	if not (head and head:IsA("BasePart")) then
		return nil
	end
	local a = Instance.new("Attachment")
	a.Name = "EventBreath"
	a.Position = Vector3.new(0, -0.2, -0.7)
	local e = Instance.new("ParticleEmitter")
	e.Texture = "rbxasset://textures/particles/smoke_main.dds"
	e.Color = ColorSequence.new(Color3.fromRGB(240, 248, 255))
	e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.45), NumberSequenceKeypoint.new(1, 1) })
	e.Size = NumberSequence.new(0.3, 1.2)
	e.Lifetime = NumberRange.new(0.8, 1.2)
	e.Speed = NumberRange.new(1.5, 2.5)
	e.EmissionDirection = Enum.NormalId.Front
	e.Rate = 0
	e.Parent = a
	a.Parent = head
	return e
end

local function clearVisuals()
	if loop then
		loop:Disconnect()
		loop = nil
	end
	clearGulls()
	if snow then
		snow:Destroy()
		snow = nil
	end
	if tint then
		local t = tint
		tint = nil
		TweenService:Create(t, TweenInfo.new(3), { TintColor = Color3.new(1, 1, 1), Saturation = 0, Brightness = 0 }):Play()
		task.delay(3.1, function()
			t:Destroy()
		end)
	end
	for _, e in puffs do
		local a = e.Parent
		if a then
			a:Destroy()
		end
	end
	puffs = {}
	for _, g in frost do
		g:Destroy()
	end
	frost = {}
	for _, j in jellies do
		if j.mesh.Parent then
			j.mesh.Scale = j.base
		end
	end
	jellies = {}
end

local function scan()
	if current == "ColdSnap" then
		-- frost marks on stiff iguanas
		local folder = workspace:FindFirstChild("Iguanas")
		local seen: { [Model]: boolean } = {}
		if folder then
			for _, m in folder:GetChildren() do
				if m:IsA("Model") and m:GetAttribute("Cold") == true and m.PrimaryPart then
					seen[m] = true
					if not frost[m] then
						local g = Instance.new("BillboardGui")
						g.Name = "EventFrost"
						g.Size = UDim2.fromOffset(34, 34)
						g.StudsOffset = Vector3.new(0, 2.2, 0)
						g.AlwaysOnTop = true
						g.MaxDistance = 140
						local t = Instance.new("TextLabel")
						t.BackgroundTransparency = 1
						t.Size = UDim2.fromScale(1, 1)
						t.Text = "❄️"
						t.TextScaled = true
						t.Parent = g
						g.Adornee = m.PrimaryPart
						g.Parent = m.PrimaryPart
						frost[m] = g
					end
				end
			end
		end
		for m, g in frost do
			if not seen[m] then
				g:Destroy()
				frost[m] = nil
			end
		end
		-- breath on everyone close by
		local root = myRoot()
		for _, p in Players:GetPlayers() do
			local c = p.Character
			local r = c and c:FindFirstChild("HumanoidRootPart")
			if c and r and r:IsA("BasePart") and root and (r.Position - root.Position).Magnitude < 70 and not puffs[c] then
				local e = puffOn(c)
				if e then
					puffs[c] = e
				end
			end
		end
		for c, e in puffs do
			if not c.Parent or not e.Parent then
				puffs[c] = nil
			end
		end
	elseif current == "JellyBloom" then
		jellies = {}
		local folder = workspace:FindFirstChild("FloatingDebris")
		if folder then
			for _, d in folder:GetChildren() do
				if d:IsA("BasePart") and d:GetAttribute("Item") == "Jelly" then
					local mesh = d:FindFirstChildOfClass("SpecialMesh")
					if mesh then
						local base = mesh:GetAttribute("BaseScale")
						if typeof(base) ~= "Vector3" then
							base = mesh.Scale
							mesh:SetAttribute("BaseScale", base)
						end
						table.insert(jellies, { mesh = mesh, base = base :: Vector3, phase = (d.Position.X + d.Position.Z) * 0.37 })
					end
				end
			end
		end
	end
end

local function step(_dt: number)
	local now = os.clock()
	if now >= nextScan then
		nextScan = now + (if lite() then 2 else 1)
		scan()
	end
	if current == "ColdSnap" then
		local camera = workspace.CurrentCamera
		if snow and camera then
			snow.CFrame = CFrame.new(camera.CFrame.Position + Vector3.new(0, 25, 0))
		end
		if now >= nextPuff then
			nextPuff = now + 2.2
			for _, e in puffs do
				e:Emit(if lite() then 2 else 4)
			end
		end
	elseif current == "JellyBloom" then
		for _, j in jellies do
			-- the bell squeezes and opens as it swims
			local s = math.sin(now * 3 + j.phase)
			j.mesh.Scale = Vector3.new(j.base.X * (1 + 0.08 * s), j.base.Y * (1 - 0.1 * s), j.base.Z * (1 + 0.08 * s))
		end
	elseif current == "Gulls" then
		local spot = spotOf("Gulls")
		if spot and #gulls == 0 then
			buildGulls()
		end
		if spot and #gulls > 0 then
			local n = 0
			for _, g in gulls do
				local a = now * g.speed + g.phase
				local pos = Vector3.new(spot.X + math.cos(a) * g.r, SURFACE + g.h + math.sin(now * 0.7 + g.phase) * 1.5, spot.Z + math.sin(a) * g.r)
				local tangent = Vector3.new(-math.sin(a), 0, math.cos(a))
				local body = CFrame.lookAt(pos, pos + tangent) * CFrame.Angles(0, 0, math.rad(-25)) -- banking into the circle
				local flap = math.sin(now * 9 + g.phase * 3) * 0.6
				for i = 1, #g.parts do
					n += 1
					if i == 1 then
						gullCfs[n] = body
					else
						local side = if i == 2 then -1 else 1
						gullCfs[n] = body * g.hinge[i] * CFrame.Angles(0, 0, -side * flap) * g.offs[i]
					end
				end
			end
			workspace:BulkMoveTo(gullParts, gullCfs, Enum.BulkMoveMode.FireCFrameChanged)
			if now >= nextCall then
				nextCall = now + math.random(25, 45) / 10
				Audio.Play("Gull", spot + Vector3.new(0, 18, 0), 0.9 + math.random() * 0.3)
			end
		end
	end
end

local function applyVisuals()
	local kind = player:GetAttribute("ActiveEvent")
	local k = if typeof(kind) == "string" and LOOK[kind] then kind else nil
	if k == current then
		return
	end
	clearVisuals()
	current = k
	if k == "ColdSnap" then
		startSnow()
	end
	if k == "ColdSnap" or k == "JellyBloom" or k == "Gulls" then
		nextScan = 0
		loop = RunService.Heartbeat:Connect(step)
	end
end

-- One-shot effects -------------------------------------------------------------------------------------------------------

local function shake(power: number)
	local camera = workspace.CurrentCamera
	if not camera then
		return
	end
	local start = os.clock()
	local conn: RBXScriptConnection
	conn = RunService.RenderStepped:Connect(function()
		local t = os.clock() - start
		if t > 0.6 then
			conn:Disconnect()
			return
		end
		local p = (0.6 - t) * power
		camera.CFrame *= CFrame.Angles(math.rad((math.random() - 0.5) * p * 6), 0, math.rad((math.random() - 0.5) * p * 6))
	end)
end

-- The lit oil: a big orange fireball over the slick, a flash of light, smoke, then gone. Looks only.
local function fireball(at: Vector3, radius: number, safe: boolean)
	local r = math.clamp(radius, 6, 40)
	local ball = Instance.new("Part")
	ball.Shape = Enum.PartType.Ball
	ball.Anchored, ball.CanCollide, ball.CanQuery, ball.CanTouch, ball.CastShadow = true, false, false, false, false
	ball.Material = Enum.Material.Neon
	ball.Color = Color3.fromRGB(255, 150, 40)
	ball.Size = Vector3.one * 2
	ball.Position = Vector3.new(at.X, SURFACE + 1, at.Z)
	local light = Instance.new("PointLight")
	light.Color = Color3.fromRGB(255, 170, 70)
	light.Range = 60
	light.Brightness = 6
	light.Parent = ball
	local fire = Instance.new("ParticleEmitter")
	fire.Texture = "rbxasset://textures/particles/fire_main.dds"
	fire.Color = ColorSequence.new(Color3.fromRGB(255, 200, 80), Color3.fromRGB(255, 80, 30))
	fire.LightEmission = 1
	fire.Size = NumberSequence.new(r * 0.5, r * 0.15)
	fire.Lifetime = NumberRange.new(0.8, 1.4)
	fire.Speed = NumberRange.new(r * 0.6, r * 1.1)
	fire.SpreadAngle = Vector2.new(70, 70)
	fire.EmissionDirection = Enum.NormalId.Top
	fire.Rate = 0
	fire.Parent = ball
	local smoke = Instance.new("ParticleEmitter")
	smoke.Texture = "rbxasset://textures/particles/smoke_main.dds"
	smoke.Color = ColorSequence.new(Color3.fromRGB(70, 60, 70))
	smoke.Transparency = NumberSequence.new(0.3, 1)
	smoke.Size = NumberSequence.new(r * 0.4, r * 0.9)
	smoke.Lifetime = NumberRange.new(2, 3)
	smoke.Speed = NumberRange.new(6, 10)
	smoke.EmissionDirection = Enum.NormalId.Top
	smoke.Rate = 0
	smoke.Parent = ball
	ball.Parent = workspace
	fire:Emit(if lite() then 20 else 45)
	smoke:Emit(if lite() then 6 else 14)
	TweenService:Create(ball, TweenInfo.new(0.45, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Size = Vector3.one * r * 2.2, Transparency = 0.4 }):Play()
	task.delay(0.45, function()
		TweenService:Create(ball, TweenInfo.new(0.9), { Transparency = 1 }):Play()
		TweenService:Create(light, TweenInfo.new(1.2), { Brightness = 0 }):Play()
	end)
	task.delay(3.5, function()
		ball:Destroy()
	end)
	Audio.Play("FireWhoosh", at, 0.7)
	Audio.Play("Bolt", at, 0.5)
	local root = myRoot()
	local d = if root then (root.Position - at).Magnitude else math.huge
	if d < 120 then
		shake(if d < 50 then 0.8 else 0.4)
	end
	if not safe then
		EdgeWarn.Pulse(Color3.fromRGB(255, 90, 40), 2) -- too close: the raft got scorched
	end
end

remote.OnClientEvent:Connect(function(action: any, a: any, b: any, c: any)
	if action == "Warn" and typeof(a) == "string" and LOOK[a] then
		cue(a, Config.EVENT_WARNING_SECONDS, true)
		if a == "RadioCall" then
			local core = raftCore()
			Audio.Play("RadioStatic", core)
			task.delay(1.6, function()
				Audio.Play("RadioStatic", core, 1.1)
			end)
		end
	elseif action == "Start" and typeof(a) == "string" and LOOK[a] then
		local seconds = if typeof(b) == "number" then b else 30
		cue(a, math.min(seconds, 60), false)
		if a == "RadioCall" then
			Audio.Play("RadioStatic", raftCore(), 0.9)
		end
	elseif action == "End" and typeof(a) == "string" and LOOK[a] then
		EdgeWarn.Hide("SeaEvent")
	elseif action == "Reward" and typeof(a) == "table" and typeof(b) == "Vector3" then
		local i = 0
		for item, n in a do
			if typeof(item) == "string" and typeof(n) == "number" then
				local delay = i * 0.3
				task.delay(delay, function()
					ItemPop.Show(item, b + Vector3.new(0, 1.5, 0), n)
				end)
				i += 1
			end
		end
	elseif action == "Sting" and typeof(a) == "Vector3" then
		EdgeWarn.Pulse(Color3.fromRGB(255, 110, 210), 1)
		Audio.Play("Bolt", a, 2.2)
		Audio.Play("Hurt", a)
	elseif action == "Flash" and typeof(a) == "Vector3" and typeof(b) == "number" then
		fireball(a, b, c == true)
	elseif action == "Need" and typeof(a) == "string" then
		local info = ItemInfo.Get(a)
		EdgeWarn.Show("SeaNeed", { icon = info.Icon, color = Color3.fromRGB(255, 160, 60), word = "Need " .. string.lower(info.Title),
			topIfLost = true, seconds = 3, sound = "UiClose" })
	elseif action == "Sink" and typeof(a) == "Vector3" then
		Audio.Play("Creak", a, 0.6)
		Audio.Play("Bubbles", a)
		task.delay(2, function()
			Audio.Play("Creak", a, 0.5)
		end)
	end
end)

player:GetAttributeChangedSignal("ActiveEvent"):Connect(applyVisuals)
applyVisuals()
