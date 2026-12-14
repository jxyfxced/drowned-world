--!strict
-- Alive boss fights on this screen (brother A 2026-12-11: "boss fights and all fights are boring", "better sfx",
-- "fights first"; Config.BOSS_LIFE, server side: server/BossKit.luau). Display only: the server decides every hit.
--   Red warnings (tag BossTell, attributes TellAt / TellSeconds): a brighter disc / strip grows from the middle until
--     it covers the warning the moment the attack lands (it turns yellow-hot at the end). A deep whoosh when one
--     starts, a thump (or the part's TellSound) when it lands.
--   Water rings / shockwaves (attributes WaveAt / WaveFrom / WaveRadius / WaveSeconds on a BossBar model): a ring of
--     pieces spreads out (BOSS_LIFE.WaveSegments, half in LiteMode).
--   Big Sal and the saucer (models with attribute LifeKind "Sal" / "Saucer"): they breathe / bob, flinch and flash
--     white when hit, and play their moods (Mood / MoodAt: Taunt, Brow, Windup, Roar, Stagger; keys in
--     BOSS_LIFE.Poses). Sal's Brow lifts his right arm to wipe his brow; the saucer blinks its light in a taunt.
--     Moves are a delta on top of where the server has them (a server move is taken as the new rest pose).
-- One PreSimulation loop; poses only within BOSS_LIFE.Range of the camera (half in LiteMode).

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local JointUtil = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("JointUtil"))
local Audio = require(script.Parent:WaitForChild("Audio"))

local L = Config.BOSS_LIFE
type Key = { t: number, Up: number?, Pitch: number?, Forward: number?, Roll: number?, Shake: number? }

local fx = Instance.new("Folder")
fx.Name = "BossLifeFx"
fx.Parent = workspace

local function camPos(): Vector3
	local cam = workspace.CurrentCamera
	return if cam then cam.CFrame.Position else Vector3.zero
end

local function lite(): boolean
	return workspace:GetAttribute("LiteMode") == true
end

local function looseThrottle(): () -> boolean
	local last = -math.huge
	return function(): boolean
		local now = os.clock()
		if now - last < 0.25 then
			return false
		end
		last = now
		return true
	end
end
local tellSoundOk = looseThrottle()
local impactSoundOk = looseThrottle()

-- Red warnings fill up ----------------------------------------------------------------------------------------------

type Tell = { src: Part, fill: Part, pos: Vector3, sound: string, born: number }
local tells: { [Part]: Tell } = {}

local HOT = Color3.fromRGB(255, 70, 40)
local WHITE_HOT = Color3.fromRGB(255, 235, 140)

local function addTell(inst: Instance)
	if not inst:IsA("Part") or tells[inst :: Part] then
		return
	end
	local src = inst :: Part
	local fill = Instance.new("Part")
	fill.Name = "TellFill"
	fill.Shape = src.Shape
	fill.Anchored, fill.CanCollide, fill.CanTouch, fill.CanQuery, fill.CastShadow = true, false, false, false, false
	fill.Material = Enum.Material.Neon
	fill.Color = HOT
	fill.Transparency = 0.2
	fill.Size = Vector3.new(0.05, 0.05, 0.05)
	fill.CFrame = src.CFrame
	fill.Parent = fx
	local snd = src:GetAttribute("TellSound")
	tells[src] = { src = src, fill = fill, pos = src.Position, sound = if typeof(snd) == "string" then snd else "BossImpact", born = os.clock() }
	if (src.Position - camPos()).Magnitude <= L.SoundRange and tellSoundOk() then
		Audio.Play("BossTell", src.Position)
	end
end

local function updateTells()
	local now = workspace:GetServerTimeNow()
	for src, t in tells do
		if not src.Parent then
			-- It landed (or was called off early: no thump then).
			local seconds = (src:GetAttribute("TellSeconds") :: number?) or 1
			if os.clock() - t.born >= seconds * 0.6 and (t.pos - camPos()).Magnitude <= L.SoundRange and impactSoundOk() then
				Audio.Play(t.sound, t.pos)
			end
			t.fill:Destroy()
			tells[src] = nil
			continue
		end
		t.pos = src.Position
		local at = src:GetAttribute("TellAt")
		local seconds = src:GetAttribute("TellSeconds")
		local k = 0
		if typeof(at) == "number" and typeof(seconds) == "number" and seconds > 0 then
			k = math.clamp((now - at) / seconds, 0, 1)
		end
		local s = src.Size
		local grow = math.max(k, 0.04)
		if src.Shape == Enum.PartType.Cylinder then
			t.fill.Size = Vector3.new(s.X + 0.06, s.Y * grow, s.Z * grow) -- a disc lying flat (axis = X)
		else
			t.fill.Size = Vector3.new(s.X * grow, s.Y + 0.06, s.Z * grow)
		end
		t.fill.CFrame = src.CFrame + Vector3.new(0, 0.04, 0)
		t.fill.Color = HOT:Lerp(WHITE_HOT, k ^ 4)
	end
end

CollectionService:GetInstanceAddedSignal("BossTell"):Connect(addTell)
for _, inst in CollectionService:GetTagged("BossTell") do
	addTell(inst)
end

-- Water rings / shockwaves -------------------------------------------------------------------------------------------

type Ring = { parts: { BasePart }, from: Vector3, radius: number, seconds: number, at: number }
local rings: { Ring } = {}

local function startRing(m: Instance)
	local from = m:GetAttribute("WaveFrom")
	local radius = m:GetAttribute("WaveRadius")
	local seconds = m:GetAttribute("WaveSeconds")
	if typeof(from) ~= "Vector3" or typeof(radius) ~= "number" or typeof(seconds) ~= "number" then
		return
	end
	if (from - camPos()).Magnitude > L.SoundRange * 2 then
		return
	end
	local n = if lite() then math.max(8, math.floor(L.WaveSegments / 2)) else L.WaveSegments
	local parts = {}
	for _ = 1, n do
		local p = Instance.new("Part")
		p.Name = "WaveBit"
		p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery, p.CastShadow = true, false, false, false, false
		p.Material = Enum.Material.Neon
		p.Color = Color3.fromRGB(170, 245, 255)
		p.Transparency = 0.15
		p.Size = Vector3.new(0.2, 0.2, 0.2)
		p.Parent = fx
		table.insert(parts, p)
	end
	table.insert(rings, { parts = parts, from = from, radius = radius, seconds = math.max(seconds, 0.1), at = os.clock() })
	Audio.Play("BossWave", from)
end

local function updateRings()
	local now = os.clock()
	for i = #rings, 1, -1 do
		local r = rings[i]
		local k = (now - r.at) / r.seconds
		if k >= 1 then
			for _, p in r.parts do
				p:Destroy()
			end
			table.remove(rings, i)
			continue
		end
		local rad = math.max(r.radius * k, 0.5)
		local n = #r.parts
		local seg = math.max(2 * math.pi * rad / n * 1.1, 0.3)
		for j, p in r.parts do
			local a = (j / n) * math.pi * 2
			local pos = r.from + Vector3.new(math.cos(a) * rad, 0.4 + math.sin(k * math.pi) * 0.8, math.sin(a) * rad)
			p.Size = Vector3.new(seg, 1.2 * (1 - k * 0.5), 1.4)
			p.CFrame = CFrame.lookAt(pos, r.from + Vector3.new(0, pos.Y - r.from.Y, 0)) -- long side along the ring
			p.Transparency = 0.15 + k * 0.7
		end
	end
end

local watchedWave: { [Instance]: boolean } = {}
local function watchWave(m: Instance)
	if watchedWave[m] then
		return
	end
	watchedWave[m] = true
	m:GetAttributeChangedSignal("WaveAt"):Connect(function()
		startRing(m)
	end)
	m.Destroying:Connect(function()
		watchedWave[m] = nil
	end)
end
CollectionService:GetInstanceAddedSignal("BossBar"):Connect(watchWave)
for _, m in CollectionService:GetTagged("BossBar") do
	watchWave(m)
end

-- Big Sal and the saucer: poses, flinch, flash -----------------------------------------------------------------------

local function mix(a: number?, b: number?, x: number): number
	local p, q = a or 0, b or 0
	return p + (q - p) * x
end

local function pose(keys: { Key }, t: number): (number, number, number, number, number)
	for i = 2, #keys do
		local a, b = keys[i - 1], keys[i]
		if t <= b.t then
			local span = math.max(b.t - a.t, 1e-3)
			local x = TweenService:GetValue(math.clamp((t - a.t) / span, 0, 1), Enum.EasingStyle.Quad, Enum.EasingDirection.InOut)
			return mix(a.Up, b.Up, x), mix(a.Pitch, b.Pitch, x), mix(a.Forward, b.Forward, x), mix(a.Roll, b.Roll, x), mix(a.Shake, b.Shake, x)
		end
	end
	local z = keys[#keys]
	return z.Up or 0, z.Pitch or 0, z.Forward or 0, z.Roll or 0, z.Shake or 0
end

local function same(a: CFrame, b: CFrame): boolean
	return (a.Position - b.Position).Magnitude < 0.01 and a.LookVector:Dot(b.LookVector) > 0.99999 and a.UpVector:Dot(b.UpVector) > 0.99999
end

-- A mover = one thing set each frame (Sal: his root part and his valve; the saucer: its whole model).
type Mover = { inst: Instance, expect: CFrame?, rest: CFrame? }
type Life = {
	model: Model,
	kind: string,
	movers: { Mover },
	last: CFrame, -- the world offset applied last frame
	keys: { Key }?,
	mood: string?,
	started: number,
	hurtAt: number,
	lastHp: number?,
	flash: Highlight?, -- the saucer only: CreatureHurt.client already flashes Big Sal (HoodBosses)
	phase: number,
	shoulder: any?, -- Motor6D or AnimationConstraint
	elbow: any?,
	armed: boolean, -- Sal's arm is posed (reset it when the Brow ends)
	glow: PointLight?,
	glowBase: number,
}
local lives: { [Model]: Life } = {}

local function pivotOf(inst: Instance): CFrame
	return if inst:IsA("Model") then inst:GetPivot() else (inst :: BasePart).CFrame
end
local function setPivot(inst: Instance, cf: CFrame)
	if inst:IsA("Model") then
		inst:PivotTo(cf)
	else
		(inst :: BasePart).CFrame = cf
	end
end

local function track(m: Instance)
	if not m:IsA("Model") or lives[m] then
		return
	end
	local kind = m:GetAttribute("LifeKind")
	if typeof(kind) ~= "string" then
		return
	end
	local model = m :: Model
	local movers: { Mover } = {}
	if kind == "Sal" then
		-- Only the rigged Sal (a Humanoid). The plain-mesh fallback is wobbled by CreatureLife.client (HoodBosses):
		-- two scripts posing the same parts would each take the other's move as the new rest and drift away.
		if not model:FindFirstChildOfClass("Humanoid") then
			return
		end
		local root = model.PrimaryPart
		if not root then
			return
		end
		table.insert(movers, { inst = root })
		local valve = model:FindFirstChild("Valve")
		if valve and valve:IsA("BasePart") then
			table.insert(movers, { inst = valve })
		end
	else
		table.insert(movers, { inst = model })
	end
	local flash: Highlight? = nil
	if kind ~= "Sal" then
		local hl = Instance.new("Highlight")
		hl.Name = "HitFlash"
		hl.FillColor = Color3.new(1, 1, 1)
		hl.FillTransparency = 0.35
		hl.OutlineTransparency = 1
		hl.DepthMode = Enum.HighlightDepthMode.Occluded
		hl.Enabled = false
		hl.Adornee = model
		hl.Parent = model
		flash = hl
	end
	local shoulder = model:FindFirstChild("RightShoulder", true)
	local elbow = model:FindFirstChild("RightElbow", true)
	local core = model:FindFirstChild("Core")
	local glow = core and core:FindFirstChild("Glow")
	local hp = model:GetAttribute("Health")
	local life: Life = {
		model = model,
		kind = kind,
		movers = movers,
		last = CFrame.identity,
		started = 0,
		hurtAt = -100,
		lastHp = if typeof(hp) == "number" then hp else nil,
		flash = flash,
		phase = math.random() * 6,
		shoulder = if shoulder and JointUtil.IsJoint(shoulder) then shoulder else nil,
		elbow = if elbow and JointUtil.IsJoint(elbow) then elbow else nil,
		armed = false,
		glow = if glow and glow:IsA("PointLight") then glow else nil,
		glowBase = if glow and glow:IsA("PointLight") then glow.Brightness else 3,
	}
	lives[model] = life
	model:GetAttributeChangedSignal("MoodAt"):Connect(function()
		local mood = model:GetAttribute("Mood")
		local set = (L.Poses :: any)[kind]
		local keys = typeof(mood) == "string" and set and set[mood]
		if keys then
			life.keys = keys
			life.mood = mood :: string
			life.started = os.clock()
			local at = pivotOf(model).Position
			if (at - camPos()).Magnitude <= L.SoundRange then
				if mood == "Roar" then
					Audio.Play("BossRoar", at, if kind == "Saucer" then 1.3 else nil)
				elseif mood == "Stagger" then
					Audio.Play("BossStagger", at)
				end
			end
		end
	end)
end

local function scan()
	for _, name in { "HoodBosses", "Aliens" } do
		local folder = workspace:FindFirstChild(name)
		if folder then
			for _, m in folder:GetChildren() do
				track(m)
			end
		end
	end
end

local SAL_HALF = Config.HOOD_BOSS.Size.Y / 2

local function updateLives(now: number)
	local cam = camPos()
	local range = L.Range * (if lite() then 0.5 else 1)
	for model, life in lives do
		if not model.Parent then
			lives[model] = nil
			continue
		end
		-- a hit: flinch keys + a white flash
		local hp = model:GetAttribute("Health")
		if typeof(hp) == "number" then
			if life.lastHp and hp < life.lastHp then
				life.hurtAt = now
				if life.mood ~= "Roar" and life.mood ~= "Stagger" and life.mood ~= "Windup" then
					local set = (L.Poses :: any)[life.kind]
					if set and set.Hit then
						life.keys = set.Hit
						life.mood = "Hit"
						life.started = now
					end
				end
			end
			life.lastHp = hp
		end
		local fl = life.flash
		if fl then
			local flashOn = now - life.hurtAt < L.FlashSeconds
			if fl.Enabled ~= flashOn then
				fl.Enabled = flashOn
			end
		end
		-- rest poses (a server move since last frame = the new rest)
		for _, mv in life.movers do
			local cur = pivotOf(mv.inst)
			local exp = mv.expect
			mv.rest = if exp and same(cur, exp) then life.last:Inverse() * cur else cur
		end
		local main = life.movers[1].rest or CFrame.identity
		local far = (main.Position - cam).Magnitude > range
		local up, pitch, forward, roll, shake = 0, 0, 0, 0, 0
		local keys = life.keys
		local moodT = -1
		if keys then
			local t = now - life.started
			if t >= keys[#keys].t then
				life.keys = nil
				life.mood = nil
			else
				up, pitch, forward, roll, shake = pose(keys, t)
				moodT = t
			end
		end
		if not far then
			if life.kind == "Saucer" then
				-- it bobs and tips a little, never still
				up += math.sin(now * 1.6 + life.phase) * 0.5
				roll += math.sin(now * 1.3 + life.phase) * 3
				pitch += math.sin(now * 1.7 + life.phase * 2) * 2
			else
				local b = math.sin(now * 1.9 + life.phase)
				up += b * 0.12
				pitch += b * 1.2
			end
			if shake > 0 then
				roll += math.sin(now * 47) * shake
				pitch += math.sin(now * 39 + 1) * shake * 0.6
			end
		end
		local offset = CFrame.identity
		if not far then
			local base = if life.kind == "Sal" then main * Vector3.new(0, -SAL_HALF, 0) else main.Position
			local look = Vector3.new(main.LookVector.X, 0, main.LookVector.Z)
			local fwd = if look.Magnitude > 0.05 then look.Unit else Vector3.zAxis
			local right = fwd:Cross(Vector3.yAxis)
			offset = CFrame.new(base + Vector3.yAxis * up + fwd * forward)
				* CFrame.fromAxisAngle(right, math.rad(pitch))
				* CFrame.fromAxisAngle(fwd, math.rad(roll))
				* CFrame.new(-base)
		end
		for _, mv in life.movers do
			if mv.inst.Parent then
				local posed = offset * (mv.rest or pivotOf(mv.inst))
				if offset ~= CFrame.identity or life.last ~= CFrame.identity then
					setPivot(mv.inst, posed)
				end
				mv.expect = posed
			end
		end
		life.last = offset
		-- Sal wipes his brow: right arm up to the forehead, a wipe across (his joints' Transform, either kind; no track plays then).
		local sh, el = life.shoulder, life.elbow
		if sh and el then
			if life.mood == "Brow" and moodT >= 0 and not far then
				local k = math.sin(math.clamp(moodT / 1.6, 0, 1) * math.pi)
				sh.Transform = CFrame.Angles(math.rad(125 * k), 0, math.rad(-20 * k + 12 * k * math.sin(moodT * 7)))
				el.Transform = CFrame.Angles(math.rad(80 * k), 0, 0)
				life.armed = true
			elseif life.armed then
				sh.Transform = CFrame.identity
				el.Transform = CFrame.identity
				life.armed = false
			end
		end
		-- The saucer's light blinks in a taunt and strobes in a roar.
		local g = life.glow
		if g then
			if (life.mood == "Taunt" or life.mood == "Roar") and moodT >= 0 and not far then
				local rate = if life.mood == "Roar" then 18 else 8
				g.Brightness = if math.sin(now * rate) > 0 then life.glowBase * 2 else life.glowBase * 0.3
			elseif g.Brightness ~= life.glowBase then
				g.Brightness = life.glowBase
			end
		end
	end
end

-- One loop for all of it ---------------------------------------------------------------------------------------------

local sinceScan = 1
RunService.PreSimulation:Connect(function(dt: number)
	sinceScan += dt
	if sinceScan >= 1 then
		sinceScan = 0
		scan()
	end
	updateTells()
	updateRings()
	updateLives(os.clock())
end)
