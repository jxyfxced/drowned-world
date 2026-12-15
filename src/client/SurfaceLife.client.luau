--!strict
-- Life on the water round you (brother A 2026-12-10: "more things spawn in water near rafts"). Looks only, on this
-- client (Config.SURFACE_LIFE). While you are out at sea (not on the Dock):
--   * every few seconds a little fish jumps out of the water near you with a splash ring (at night they glow),
--   * by day now and then a pod of dolphins swims by, leaps, rides beside your raft or comes to look at you (below),
--   * now and then a sea turtle paddles by on the surface.
-- Things to catch (debris, sea-floor loot) still come from the server (DebrisService, SeaLootService).

local AssetService = game:GetService("AssetService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local Audio = require(script.Parent:WaitForChild("Audio"))
local WaterFx = require(script.Parent:WaitForChild("WaterFx"))
local DolphinLook = require(script.Parent:WaitForChild("DolphinLook"))

local L = Config.SURFACE_LIFE
local player = Players.LocalPlayer
local rng = Random.new()
local SEA_Y = Config.RAFT_DECK_Y + Config.WATER_SURFACE_OFFSET

local folder = Instance.new("Folder")
folder.Name = "SurfaceLife"
folder.Parent = workspace

local templates: { [string]: BasePart } = {}
for name, look in { Fish = L.Fish, Turtle = L.Turtle } do -- the dolphin: DolphinLook
	task.spawn(function()
		if look.Mesh == "" then
			return
		end
		for _ = 1, 4 do -- a failed load is tried again 30 s later (a new asset can still be processing)
			local ok, mesh = pcall(function()
				return AssetService:CreateMeshPartAsync(Content.fromUri(look.Mesh), { CollisionFidelity = Enum.CollisionFidelity.Box })
			end)
			if ok and mesh then
				mesh.TextureID = look.Texture
				mesh.Size = look.Size
				mesh.Anchored, mesh.CanCollide, mesh.CanQuery, mesh.CanTouch = true, false, false, false
				templates[name] = mesh
				return
			end
			task.wait(30)
		end
	end)
end

local function make(name: string, color: Color3): BasePart
	local t = templates[name]
	local p: BasePart
	if t then
		p = t:Clone()
	else
		local part = Instance.new("Part")
		part.Shape = Enum.PartType.Ball
		part.Size = (L :: any)[name].Size
		part.Color = color
		part.Anchored, part.CanCollide, part.CanQuery, part.CanTouch = true, false, false, false
		p = part
	end
	p.CastShadow = false
	p.Parent = folder
	return p
end

local function night(): boolean
	return workspace:GetAttribute("IsNight") == true
end

-- A little splash: crisp drops and a foam ring on the water (WaterFx; `size` stays for the callers).
local function splash(at: Vector3, size: number, sound: boolean)
	WaterFx.Splash(Vector3.new(at.X, SEA_Y, at.Z), math.clamp(size / 20, 0.08, 0.3))
	if sound then
		Audio.Play("Splash", at, 1.25)
	end
end

-- Where am I? nil when not at sea (on the Dock, dead, or high up a building).
local function centre(): Vector3?
	if player:GetAttribute("InLobby") == true then
		return nil
	end
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root or math.abs(root.Position.Y - SEA_Y) > L.MaxHeight then
		return nil
	end
	return root.Position
end

local function spotNear(c: Vector3, minR: number, maxR: number): Vector3
	local a = rng:NextNumber(0, math.pi * 2)
	local r = rng:NextNumber(minR, maxR)
	return Vector3.new(c.X + math.cos(a) * r, SEA_Y, c.Z + math.sin(a) * r)
end

-- Moves a part along an arc out of the water and back in (a jump), facing where it goes.
local function leap(p: BasePart, from: Vector3, to: Vector3, height: number, seconds: number, ring: number, sound: boolean)
	splash(from, ring, sound)
	local t0 = os.clock()
	local dir = (to - from)
	local conn
	conn = RunService.RenderStepped:Connect(function()
		local k = (os.clock() - t0) / seconds
		if k >= 1 or not p.Parent then
			conn:Disconnect()
			if p.Parent then
				splash(to, ring, false)
			end
			return
		end
		local pos = from + dir * k + Vector3.new(0, math.sin(k * math.pi) * height, 0)
		local slope = math.cos(k * math.pi) * height * math.pi / math.max(dir.Magnitude, 0.1)
		local flat = Vector3.new(dir.X, 0, dir.Z).Unit
		p.CFrame = CFrame.lookAt(pos, pos + flat + Vector3.new(0, slope, 0))
	end)
	task.wait(seconds)
end

local function fishJump(c: Vector3)
	local glow = night()
	local p = make("Fish", Color3.fromRGB(150, 200, 230))
	if glow then
		p.Material = Enum.Material.Neon
		p.Color = Color3.fromRGB(110, 255, 230)
		if p:IsA("MeshPart") then
			p.TextureID = ""
		end
	end
	local from = spotNear(c, L.Near[1], L.Near[2])
	local a = rng:NextNumber(0, math.pi * 2)
	local len = rng:NextNumber(4, 8)
	local to = from + Vector3.new(math.cos(a) * len, 0, math.sin(a) * len)
	leap(p, from, to, rng:NextNumber(2, 3.5), rng:NextNumber(0.7, 1), 1.2, false)
	p:Destroy()
end

-- Dolphin pods (a/dolphins 2026-12-13, the boss: "better animations on the dolphins"). A pod of 2-4 bottlenoses, each
-- the rigged Blender dolphin (DolphinLook: the body bends up and down from the tail), each a little apart and a little
-- behind the one before, out of step. They swim with the dorsal fin cutting the surface, steer (leaning into turns),
-- and every few seconds the pod leaps in arcs one after another (a splash out, a clean entry), rolls up to breathe
-- (a puff from the blowhole), now and then one spins in the air or slaps its tail on the water. Three ways to come:
--   * past you, further out (most of the time),
--   * riding beside your raft or boat while it moves (leaping alongside),
--   * curious, when you are in the water: one or two swim up close, hang there tilting the head and looking at you
--     (the eyes follow you), chatter, then swim off. They never flee.
type Dol = {
	look: DolphinLook.Look,
	side: number, -- studs to the side of the pod line (+ = away from you)
	back: number, -- studs behind the leader
	delay: number, -- seconds behind the leader when the pod does something
	pos: Vector3,
	heading: Vector3,
	speed: number,
	act: string?, -- Leap / Spin / Breathe / TailSlap / Chatter, nil = swimming
	actT0: number,
	actDur: number,
	actFrom: Vector3,
	actTo: Vector3,
	actH: number,
	actFlag: number,
	pending: { kind: string, at: number }?,
	bob: number,
	curious: boolean,
}

local function humanoidSwimming(): boolean
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	return hum ~= nil and hum:GetState() == Enum.HumanoidStateType.Swimming
end

local function myRoot(): BasePart?
	local char = player.Character
	return char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
end

local function flat(v: Vector3): Vector3
	local f = Vector3.new(v.X, 0, v.Z)
	return if f.Magnitude > 1e-3 then f.Unit else Vector3.new(0, 0, -1)
end

-- open sea here? (the first thing straight down is the terrain's water, not a dock, a roof or an island)
local clearParams = RaycastParams.new()
clearParams.FilterType = Enum.RaycastFilterType.Exclude
local function openSea(at: Vector3): boolean
	clearParams.FilterDescendantsInstances = { folder, player.Character :: Instance }
	local hit = workspace:Raycast(Vector3.new(at.X, SEA_Y + 25, at.Z), Vector3.new(0, -32, 0), clearParams)
	return hit ~= nil and hit.Instance == workspace.Terrain and hit.Material == Enum.Material.Water
end

local function dolphins(c: Vector3)
	local root = myRoot()
	if not root then
		return
	end
	local len = L.DolphinLength
	local depth = len * 0.1 -- the anchor under the surface: the back and dorsal fin break the water
	local J = L.DolphinLeap
	local lite = workspace:GetAttribute("LiteMode") == true
	local vel = root.AssemblyLinearVelocity
	local moving = Vector3.new(vel.X, 0, vel.Z).Magnitude > 5
	local mode = "Pass"
	if humanoidSwimming() and rng:NextNumber() < L.DolphinCuriousChance then
		mode = "Curious"
	elseif moving and rng:NextNumber() < L.DolphinRideChance then
		mode = "Ride"
	end
	local n = rng:NextInteger(L.DolphinPod[1], if lite then math.min(2, L.DolphinPod[2]) else L.DolphinPod[2])
	local V = L.DolphinSpeed
	-- a line through open sea: every few seconds of the pass (or where they come from and stop) must be water, else try
	-- another side; no pod at all if none is clear (in a harbor, beside an island)
	local away, along, dist = Vector3.zero, Vector3.zero, 0
	local ok = false
	for _ = 1, 6 do
		local a = rng:NextNumber(0, math.pi * 2)
		away = Vector3.new(math.cos(a), 0, math.sin(a)) -- from you out to the pod's line
		along = Vector3.new(-away.Z, 0, away.X)
		dist = rng:NextNumber(L.DolphinDist[1], L.DolphinDist[2])
		local c0 = Vector3.new(c.X, SEA_Y, c.Z)
		local pts = if mode == "Pass"
			then { c0 + away * dist - along * (V * 9), c0 + away * dist - along * (V * 4), c0 + away * dist, c0 + away * dist + along * (V * 5), c0 + away * dist + along * (V * 10) }
			elseif mode == "Curious" then { c0 + away * 60, c0 + away * 30, c0 + away * 12 }
			else { c0 + away * 18, c0 - away * 18 }
		ok = true
		for _, q in pts do
			if not openSea(q) then
				ok = false
				break
			end
		end
		if ok then
			break
		end
	end
	if not ok then
		return
	end
	-- the real top of the sea (terrain cells sit a little above SEA_Y; under a raft there is none): the dorsal fin
	-- must cut the real surface
	local SURF = WaterFx.Top(Vector3.new(c.X, SEA_Y, c.Z) + away * 30) or WaterFx.Top(Vector3.new(c.X, SEA_Y, c.Z)) or SEA_Y
	local rideSide = if rng:NextNumber() < 0.5 then 1 else -1
	local start: Vector3
	if mode == "Pass" then
		start = Vector3.new(c.X, SURF, c.Z) + away * dist - along * (V * 9)
	elseif mode == "Ride" then
		local fwd = flat(vel)
		local right = fwd:Cross(Vector3.new(0, 1, 0))
		start = Vector3.new(c.X, SURF, c.Z) - fwd * 40 + right * rideSide * 18
		along = fwd
	else
		start = Vector3.new(c.X, SURF, c.Z) + away * 60
		along = -away
	end
	local pod: { Dol } = {}
	for i = 1, n do
		local k = i - 1
		local look = DolphinLook.new(folder, len * rng:NextNumber(0.88, 1.05))
		local side = (if k % 2 == 0 then 1 else -1) * math.ceil(k / 2) * rng:NextNumber(3.2, 4.8)
		local back = k * rng:NextNumber(2.5, 4.5)
		local pos = start + away * side - along * back - Vector3.new(0, depth, 0)
		local d: Dol = { look = look, side = side, back = back, delay = k * rng:NextNumber(0.22, 0.45) + rng:NextNumber(0, 0.12),
			pos = pos, heading = along, speed = V, act = nil, actT0 = 0, actDur = 0, actFrom = pos, actTo = pos, actH = 0,
			actFlag = 0, pending = nil, bob = rng:NextNumber(0, 6), curious = mode == "Curious" and k < 2 }
		look.anchor.CFrame = CFrame.lookAt(pos, pos + along)
		DolphinLook.Base(look, "Swim")
		table.insert(pod, d)
	end
	local t0 = os.clock()
	local life = if mode == "Pass" then 18 + 2 * n elseif mode == "Ride" then rng:NextNumber(14, 20) else 20
	local hangFrom, hangUntil = math.huge, 0
	local nextAct = t0 + rng:NextNumber(1.5, 3)
	local leaving = false
	local leaveAt = math.huge

	local function startAct(d: Dol, kind: string, now: number)
		d.act, d.actT0, d.actFlag = kind, now, 0
		local h = d.heading
		if kind == "Leap" or kind == "Spin" then
			local big = if kind == "Spin" then 1.3 else 1
			local lenK = J.Length * rng:NextNumber(0.85, 1.1) * big
			d.actDur = J.Seconds * rng:NextNumber(0.92, 1.08) * (if kind == "Spin" then 1.15 else 1)
			d.actFrom = Vector3.new(d.pos.X, SURF - depth, d.pos.Z)
			d.actTo = d.actFrom + h * lenK
			d.actH = J.Height * rng:NextNumber(0.85, 1.1) * big
			DolphinLook.Once(d.look, kind, 1.6 / d.actDur)
		elseif kind == "Breathe" then
			d.actDur = 2.0
			DolphinLook.Once(d.look, "Breathe")
		elseif kind == "TailSlap" then
			d.actDur = 1.6
			DolphinLook.Once(d.look, "TailSlap")
		elseif kind == "Chatter" then
			d.actDur = 1.2
			DolphinLook.Once(d.look, "Chatter")
		end
	end

	local function podDo(kind: string, now: number, solo: boolean)
		for i, d in pod do
			if solo and i > 1 then
				break
			end
			-- the others copy the leader a moment later; now and then one does a plain leap instead of the trick
			local k = kind
			if i > 1 and (kind == "Spin" or kind == "TailSlap") and rng:NextNumber() < 0.6 then
				k = if kind == "Spin" then "Leap" else "Breathe"
			end
			d.pending = { kind = k, at = now + d.delay }
		end
	end

	-- where each dolphin wants to be now
	local function goal(d: Dol, now: number, me: Vector3?): Vector3
		local t = now - t0
		if leaving then
			return d.pos + d.heading * 60
		end
		if mode == "Pass" then
			return start + along * (V * t) + away * d.side - along * d.back
		elseif mode == "Ride" then
			local r = myRoot()
			if r then
				local v = r.AssemblyLinearVelocity
				local fwd = if Vector3.new(v.X, 0, v.Z).Magnitude > 2 then flat(v) else along
				along = fwd
				local right = fwd:Cross(Vector3.new(0, 1, 0))
				return Vector3.new(r.Position.X, SURF, r.Position.Z) + fwd * (6 - d.back) + right * rideSide * (13 + math.abs(d.side))
			end
			return d.pos + d.heading * 20
		else
			if me and d.curious then
				local fromMe = flat(d.pos - me)
				local sideways = fromMe:Cross(Vector3.new(0, 1, 0)) * (if d.side >= 0 then 1 else -1) * 2.5
				return Vector3.new(me.X, SURF, me.Z) + fromMe * L.DolphinCuriousDist + sideways
			end
			return (me or c) + away * (14 + d.back) + along * d.side
		end
	end

	local conn: RBXScriptConnection
	conn = RunService.RenderStepped:Connect(function(dt)
		dt = math.min(dt, 0.1)
		local now = os.clock()
		local r = myRoot()
		local me = r and r.Position
		local cam = workspace.CurrentCamera
		local camPos = cam and cam.CFrame.Position or Vector3.zero
		-- the pod's plan
		if not leaving and (now - t0 > life or centre() == nil or (mode == "Ride" and r and Vector3.new(r.AssemblyLinearVelocity.X, 0, r.AssemblyLinearVelocity.Z).Magnitude < 1.5 and now - t0 > 4)) then
			leaving = true
			leaveAt = now
			podDo(if rng:NextNumber() < 0.6 then "Leap" else "Breathe", now, false)
		end
		if mode == "Curious" and not leaving and me then
			local lead = pod[1]
			local close = (Vector3.new(lead.pos.X, me.Y, lead.pos.Z) - me).Magnitude < L.DolphinCuriousDist + 4
			if close and hangFrom == math.huge then
				hangFrom = now
				hangUntil = now + rng:NextNumber(5, 8)
				task.delay(rng:NextNumber(1.2, 2.5), function()
					if conn.Connected then
						podDo("Chatter", os.clock(), true)
					end
				end)
			end
			if now > hangUntil and hangFrom ~= math.huge then
				leaving = true
				leaveAt = now
				for _, d in pod do
					d.heading = flat(d.pos - me)
				end
				podDo("Breathe", now, false)
			end
		end
		if now >= nextAct and not leaving and not (mode == "Curious" and hangFrom ~= math.huge) then
			local roll = rng:NextNumber()
			if mode == "Curious" then
				nextAct = now + rng:NextNumber(3, 5)
				if roll < 0.5 then
					podDo("Breathe", now, false)
				end
			else
				nextAct = now + rng:NextNumber(2.4, 4.2)
				if roll < L.DolphinSpinChance then
					podDo("Spin", now, false)
				elseif roll < L.DolphinSpinChance + L.DolphinSlapChance then
					podDo("TailSlap", now, false)
				elseif roll < 0.35 then
					podDo("Breathe", now, false)
				elseif roll < 0.93 then
					podDo("Leap", now, false)
				end
			end
		end
		local allGone = true
		for i, d in pod do
			local look = d.look
			if look.dead then
				continue
			end
			if d.pending and now >= d.pending.at and d.act == nil then
				startAct(d, d.pending.kind, now)
				d.pending = nil
			end
			local yaw = 0
			local cf: CFrame
			if d.act == "Leap" or d.act == "Spin" then
				local k = (now - d.actT0) / d.actDur
				if k >= 1 then
					d.act = nil
					d.pos = Vector3.new(d.actTo.X, SURF - depth, d.actTo.Z)
					cf = CFrame.lookAt(d.pos, d.pos + d.heading)
				else
					local top = SURF + d.actH
					local y0 = d.actFrom.Y
					local p = d.actFrom:Lerp(d.actTo, k) + Vector3.new(0, (top - y0) * math.sin(k * math.pi), 0)
					local slope = (top - y0) * math.pi * math.cos(k * math.pi) / math.max((d.actTo - d.actFrom).Magnitude, 0.1)
					-- out of the water and back in: a splash each time it crosses the surface
					if d.actFlag == 0 and p.Y > SURF then
						d.actFlag = 1
						splash(p, 3.6, i == 1)
					elseif d.actFlag == 1 and p.Y < SURF and k > 0.5 then
						d.actFlag = 2
						splash(p, 2.6, false)
					end
					d.pos = p
					cf = CFrame.lookAt(p, p + d.heading + Vector3.new(0, slope, 0))
				end
			else
				local g = goal(d, now, me)
				local to = Vector3.new(g.X - d.pos.X, 0, g.Z - d.pos.Z)
				local want = if to.Magnitude > 0.5 then to.Unit else d.heading
				local hanging = mode == "Curious" and d.curious and hangFrom ~= math.huge and not leaving
				if hanging and me then
					want = flat(me - d.pos) -- turn to face you
				end
				-- steer toward it at a dolphin's turn rate (leaning into the turn)
				local cross = d.heading:Cross(want).Y
				local ang = math.acos(math.clamp(d.heading:Dot(want), -1, 1))
				local maxTurn = 1.4 * dt
				local turn = math.clamp(ang, 0, maxTurn) * (if cross < 0 then -1 else 1)
				d.heading = flat(CFrame.fromAxisAngle(Vector3.new(0, 1, 0), turn):VectorToWorldSpace(d.heading))
				if ang < 1e-3 then
					d.heading = want
				end
				yaw = turn / math.max(dt, 1e-3)
				local wantSpeed = if leaving then V * 1.5
					elseif hanging then 0.4
					elseif d.act == "TailSlap" then 1.5
					else math.clamp(to.Magnitude * 0.9, 2.5, V * 1.8)
				d.speed += (wantSpeed - d.speed) * math.min(dt * 1.5, 1)
				d.pos += d.heading * d.speed * dt
				local y = SURF - depth + math.sin(now * 1.3 + d.bob) * 0.12
				if hanging then
					y = SURF - depth * 0.45
				end
				if d.act == "Breathe" or d.act == "Chatter" then
					local k = math.clamp((now - d.actT0) / d.actDur, 0, 1)
					y += depth * 0.75 * math.sin(math.min(k / 0.7, 1) * math.pi)
				end
				if leaving and now - leaveAt > 2.5 then
					y -= math.min((now - leaveAt - 2.5) * 2.5, 9) -- dives away
				end
				d.pos = Vector3.new(d.pos.X, y, d.pos.Z)
				if d.act and now - d.actT0 >= d.actDur then
					d.act = nil
				end
				if d.act == "TailSlap" then
					local k = (now - d.actT0) / d.actDur
					for s, at in { 0.4, 0.75 } do
						if d.actFlag < s and k >= at then
							d.actFlag = s
							splash(DolphinLook.Tail(look), 4.5, i == 1)
						end
					end
				end
				-- the clip under everything: hang and look (Curious), cruise or sprint
				if hanging then
					DolphinLook.Base(look, "Curious")
				elseif d.speed > V * 1.25 then
					DolphinLook.Base(look, "FastSwim", math.clamp(d.speed / (V * 1.4), 0.8, 1.5))
				elseif d.speed > 3.5 then
					DolphinLook.Base(look, "Swim", math.clamp(d.speed / V, 0.6, 1.6))
				else
					DolphinLook.Base(look, "Idle")
				end
				cf = CFrame.lookAt(d.pos, d.pos + d.heading)
			end
			look.anchor.CFrame = cf
			DolphinLook.Turn(look, if d.act then 0 else math.clamp(yaw / 1.2, -1, 1))
			-- the eyes: on you when you are close (cheap: only then)
			if me and (d.pos - camPos).Magnitude < 45 then
				DolphinLook.LookAt(look, if (d.pos - me).Magnitude < 30 then me + Vector3.new(0, 1.5, 0) else nil)
			end
			if leaving and now - leaveAt > 6.5 then
				DolphinLook.Destroy(look)
			else
				allGone = false
			end
		end
		if allGone or now - t0 > 60 then
			conn:Disconnect()
			for _, d in pod do
				if not d.look.dead then
					DolphinLook.Destroy(d.look)
				end
			end
		end
	end)
end

local function turtle(c: Vector3)
	local p = make("Turtle", Color3.fromRGB(80, 160, 90))
	local a = rng:NextNumber(0, math.pi * 2)
	local side = Vector3.new(math.cos(a), 0, math.sin(a))
	local along = Vector3.new(-side.Z, 0, side.X)
	local dist = rng:NextNumber(L.Near[1], L.Near[2] * 0.8)
	local from = Vector3.new(c.X, SEA_Y - 0.25, c.Z) + side * dist - along * 45
	local seconds = 90 / L.TurtleSpeed
	local t0 = os.clock()
	local conn
	conn = RunService.RenderStepped:Connect(function()
		local k = (os.clock() - t0) / seconds
		if k >= 1 or not p.Parent then
			conn:Disconnect()
			p:Destroy()
			return
		end
		local t = os.clock() - t0
		local pos = from + along * (90 * k) + Vector3.new(0, math.sin(t * 2) * 0.12, 0)
		p.CFrame = CFrame.lookAt(pos, pos + along) * CFrame.Angles(0, 0, math.sin(t * 2.4) * math.rad(6))
	end)
end

local function loop(every: { number }, fn: (Vector3) -> (), dayOnly: boolean)
	task.spawn(function()
		task.wait(rng:NextNumber(every[1], every[2]) * 0.5)
		while true do
			local c = centre()
			if c and not (dayOnly and night()) then
				task.spawn(fn, c)
			end
			task.wait(rng:NextNumber(every[1], every[2]))
		end
	end)
end

if L.Enabled then
	loop(L.FishEvery, fishJump, false)
	loop(L.DolphinEvery, dolphins, true)
	loop(L.TurtleEvery, turtle, true)
end
