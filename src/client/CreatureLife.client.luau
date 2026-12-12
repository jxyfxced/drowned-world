--!strict
-- Every creature acts alive before it spots you (brother A 2026-12-10: "things need idle actions before being alerted
-- by avatar and scratching, but everything else as well"). Looks only, on each client; the server still moves the
-- real parts and decides everything (Config.CREATURE_LIFE).
--   * calm (not after anyone yet): it breathes, and every few seconds does a little action: scratch, sniff, look
--     around, yawn or nap (a 💤 bubble). A disguised mimic plank only twitches now and then (a clue for sharp eyes).
--   * moving: it waddles and bobs.
--   * the moment it spots someone (its State turns to an alert one): a ❗ pops over it, a hop and the Alert sound.
--   * about to strike (a tell state): it crouches and pulls back over Windup.Seconds, shaking harder (the tell).
--   * hit (its Health attribute drops): knocked back nose-up, then springs back (Recoil).
--   * breathing always has a slow sway, so nothing stands frozen (not a disguised mimic: that would give it away).
--   * dogs (Dog = true, 2026-12-11): wag their rear (and the block tail), sit, sniff the deck, tilt their head at you
--     when you are close, and trot with a bigger bounce. One Heartbeat loop; LiteMode halves the range.
-- Person-shaped ones (a Humanoid: Soggies, Big Sal) are animated by the server's Animator instead; here they only get
-- the ❗ and, while calm, now and then the scratch-and-look-around move (PersonIdle) played on this client.
--
-- How the wobble works: each frame the server's last CFrame of every anchored part is the "base"; the look is
-- base turned by a small offset round the model's main part. When the server moves a part, its new CFrame differs from
-- the one this script set, so it becomes the new base.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local Audio = require(script.Parent:WaitForChild("Audio"))

local C = Config.CREATURE_LIFE
local camera = workspace.CurrentCamera
local _player = Players.LocalPlayer

type Rec = {
	model: Model,
	kind: any,
	seed: number,
	base: { [BasePart]: CFrame },
	set: { [BasePart]: CFrame },
	lastPos: Vector3?,
	speed: number,
	calm: boolean?,
	action: string?,
	actionAt: number,
	nextAction: number,
	alertAt: number,
	attackAt: number,
	attackSeen: { [string]: any },
	bubble: BillboardGui?,
	parts: { BasePart },
	partsAt: number,
	personTrack: AnimationTrack?,
	tellAt: number,
	hitAt: number,
	lastHealth: number?,
	tail: BasePart?,
	tellState: string?,
	rigged: boolean?,
}

local recs: { [Model]: Rec } = {}
local rng = Random.new()

-- How long each idle action lasts (seconds).
local LENGTH = { Scratch = 1.4, Sniff = 1.2, Look = 2.2, Yawn = 1.6, Nap = 4.5, Twitch = 0.5, Wag = 1.8, Sit = 4, Tilt = 1.6 }
local DEFAULT_ACTIONS = { "Scratch", "Sniff", "Look", "Scratch", "Yawn", "Nap" }

local function stateOf(rec: Rec): string
	local k = rec.kind
	if k.Attr then
		return if rec.model:GetAttribute(k.Attr) == true then "Alert" else "Calm"
	end
	local s = rec.model:GetAttribute("State")
	if typeof(s) ~= "string" then
		return "Other"
	end
	if k.Calm and table.find(k.Calm, s) then
		return "Calm"
	end
	if k.Tell and table.find(k.Tell, s) then
		return "Tell"
	end
	if k.Alert and table.find(k.Alert, s) then
		return "Alert"
	end
	return "Other"
end

local function bubble(rec: Rec, text: string?, color: Color3?)
	local root = rec.model.PrimaryPart
	if not root then
		return
	end
	local gui = rec.bubble
	if not text then
		if gui then
			gui.Enabled = false
		end
		return
	end
	if not gui then
		local g = Instance.new("BillboardGui")
		g.Name = "LifeBubble"
		g.Size = UDim2.fromOffset(46, 46)
		g.AlwaysOnTop = true
		g.LightInfluence = 0
		g.MaxDistance = C.Range
		local label = Instance.new("TextLabel")
		label.Name = "Text"
		label.Size = UDim2.fromScale(1, 1)
		label.BackgroundTransparency = 1
		label.TextScaled = true
		label.Font = Enum.Font.FredokaOne
		label.TextStrokeTransparency = 0.2
		label.Parent = g
		g.Parent = rec.model
		gui = g
		rec.bubble = g
	end
	local g = gui :: BillboardGui
	g.Adornee = root
	local _, size = rec.model:GetBoundingBox()
	g.StudsOffset = Vector3.new(0, size.Y / 2 + 1.6, 0)
	local label = g:FindFirstChild("Text") :: TextLabel
	label.Text = text
	label.TextColor3 = color or Color3.new(1, 1, 1)
	g.Enabled = true
end

local function personIdle(rec: Rec)
	local h = rec.model:FindFirstChildOfClass("Humanoid")
	local animator = h and h:FindFirstChildOfClass("Animator")
	if not animator or not C.PersonIdle or C.PersonIdle == "" then
		return
	end
	if not rec.personTrack then
		local a = Instance.new("Animation")
		a.AnimationId = "rbxassetid://" .. C.PersonIdle
		local ok, t = pcall(function()
			return (animator :: Animator):LoadAnimation(a)
		end)
		if not (ok and t) then
			return
		end
		t.Priority = Enum.AnimationPriority.Action
		t.Looped = false
		rec.personTrack = t
	end
	local t = rec.personTrack :: AnimationTrack
	if not t.IsPlaying then
		t:Play(0.3)
	end
end

local function track(model: Model, kind: any)
	if recs[model] then
		return
	end
	recs[model] = {
		model = model,
		kind = kind,
		seed = rng:NextNumber(0, 100),
		base = {},
		set = {},
		speed = 0,
		actionAt = 0,
		nextAction = os.clock() + rng:NextNumber(0.5, 3),
		alertAt = -100,
		attackAt = -100,
		attackSeen = {},
		parts = {},
		partsAt = -100,
		tellAt = -100,
		hitAt = -100,
		lastHealth = model:GetAttribute("Health") :: number?,
	}
	for _, key in kind.Attack or {} do -- counters as they are now; only a later bump is a bite
		recs[model].attackSeen[key] = model:GetAttribute(key) or 0
	end
	model.Destroying:Once(function()
		recs[model] = nil
	end)
end

local function watch(folderName: string, kind: any)
	task.spawn(function()
		local folder = workspace:WaitForChild(folderName, math.huge)
		local function add(child: Instance)
			if child:IsA("Model") then
				track(child, kind)
			end
		end
		for _, c in folder:GetChildren() do
			add(c)
		end
		folder.ChildAdded:Connect(add)
		folder.ChildRemoved:Connect(function(c)
			if c:IsA("Model") then
				recs[c] = nil
			end
		end)
	end)
end

for name, kind in C.Folders do
	watch(name, kind)
end

local function same(a: CFrame, b: CFrame): boolean
	return (a.Position - b.Position).Magnitude < 1e-3 and a.LookVector:Dot(b.LookVector) > 0.99999 and a.UpVector:Dot(b.UpVector) > 0.99999
end

local function ease(p: number): number
	return math.sin(math.clamp(p, 0, 1) * math.pi)
end

local function smooth(p: number): number
	p = math.clamp(p, 0, 1)
	return p * p * (3 - 2 * p)
end

-- Up, hold, down: for poses held a while (a dog sitting).
local function hold(p: number): number
	return smooth(p / 0.2) * smooth((1 - p) / 0.2)
end

-- The offset (in the main part's space) for this frame. toMe = the camera in the creature's own space.
local function offsetFor(rec: Rec, now: number, state: string, toMe: Vector3): CFrame
	local t = now + rec.seed
	local s = C.Strength * (rec.kind.Strength or 1)
	local isDog = rec.kind.Dog == true
	-- breathing and a slow sway: never frozen
	local hidden = state == "Calm" and rec.kind.CalmDrift -- a disguised mimic plank must not sway like a creature
	local y, roll, pitch, yaw, z = math.sin(t * 2.2) * 0.05 * s, if hidden then 0 else math.sin(t * 0.9) * math.rad(C.Sway) * s, 0, 0, 0
	local front = CFrame.identity -- extra turn round the front feet (a dog sitting or wagging its rear)
	if rec.speed > 1.5 and not (state == "Calm" and rec.kind.CalmDrift) then
		local w = t * (6 + math.min(rec.speed, 20) * 0.35)
		local bounce = if isDog then C.Dog.TrotBounce else 1
		roll = math.sin(w) * math.rad(7) * s
		y += math.abs(math.sin(w)) * 0.22 * s * bounce
		pitch = math.rad(4) * s + (if isDog then math.sin(w * 2) * math.rad(3) * s else 0)
	end
	if state == "Tell" then -- the wind-up: crouch and pull back over Windup.Seconds, shaking harder as it fills
		local W = C.Windup
		local k = smooth((now - rec.tellAt) / W.Seconds)
		y -= W.Crouch * k * s
		z += W.Back * k * s
		pitch -= math.rad(W.Pitch) * k * s
		roll = math.sin(t * 40) * math.rad(1 + 3 * k) * s
	end
	local since = now - rec.alertAt
	if since < 0.45 then -- the hop when it spots you
		y += ease(since / 0.45) * 1.4 * s
		pitch -= ease(since / 0.45) * math.rad(10) * s
	end
	local R = C.Recoil
	local hurt = (now - rec.hitAt) / R.Seconds
	if hurt >= 0 and hurt < 1 then -- knocked back, nose up, springs back
		local k = if hurt < 0.2 then hurt / 0.2 else 1 - (hurt - 0.2) / 0.8
		k = smooth(k)
		z += R.Back * k * s
		pitch += math.rad(R.Pitch) * k * s
		roll += math.sin(hurt * math.pi * 5) * math.rad(4) * (1 - hurt) * s
	end
	local L = C.Lunge
	local hit = (now - rec.attackAt) / L.Seconds
	if hit >= 0 and hit < 1 then -- the bite: a fast snap forward (first quarter), then ease back
		local k = if hit < 0.25 then math.sin(hit / 0.25 * math.pi / 2) else 1 - (hit - 0.25) / 0.75
		k = k * k * (3 - 2 * k)
		z -= L.Forward * k * s
		y += L.Rise * math.sin(hit * math.pi) * s
		pitch -= math.rad(L.Dip) * k * s
		return CFrame.new(0, y, z) * CFrame.Angles(pitch, yaw, roll)
	end
	local a = rec.action
	if a and state == "Calm" and rec.speed <= 1.5 then
		local p = (now - rec.actionAt) / (LENGTH[a] or 1)
		local e = ease(p)
		if a == "Scratch" then
			roll += math.rad(9) * e * s + math.sin(t * 34) * math.rad(4) * e * s
			y += math.abs(math.sin(t * 34)) * 0.06 * e * s
		elseif a == "Sniff" then
			pitch += math.max(0, math.sin(p * math.pi * 4)) * math.rad(11) * s
			if isDog then -- nose to the deck, little steps of the head
				pitch -= math.rad(14) * e * s
				yaw += math.sin(p * math.pi * 3) * math.rad(10) * e * s
			end
		elseif a == "Look" then
			yaw += math.sin(p * math.pi * 2) * math.rad(38) * s
		elseif a == "Yawn" then
			pitch -= math.rad(16) * e * s
			y += 0.12 * e * s
		elseif a == "Nap" then
			y -= 0.25 * e * s
			pitch += math.rad(6) * e * s + math.sin(t * 1.5) * math.rad(1.5) * s
		elseif a == "Twitch" then
			roll += math.sin(p * math.pi * 6) * math.rad(10) * e * s
		elseif a == "Wag" then -- the whole rear wiggles, a happy little bounce
			front = CFrame.Angles(0, math.sin(t * 18) * math.rad(C.Dog.Wag) * e * s, 0)
			y += math.abs(math.sin(t * 9)) * 0.08 * e * s
		elseif a == "Sit" then -- rear down, nose up, held
			local h = hold(p)
			front = CFrame.Angles(math.rad(22) * h * s, 0, 0)
			roll *= 1 - h
		elseif a == "Tilt" then -- turns to you and tilts its head: "huh?"
			local want = math.clamp(math.atan2(-toMe.X, -toMe.Z), -math.rad(35), math.rad(35))
			local h = hold(p)
			yaw += want * h
			roll += math.rad(14) * h * s * (if math.floor(rec.seed) % 2 == 0 then 1 else -1)
		end
	end
	local off = CFrame.new(0, y, z) * CFrame.Angles(pitch, yaw, roll)
	if front ~= CFrame.identity then
		off = off * CFrame.new(0, -0.4, -1) * front * CFrame.new(0, 0.4, 1)
	end
	return off
end

RunService.Heartbeat:Connect(function(dt: number)
	local now = os.clock()
	local camPos = camera.CFrame.Position
	local range = C.Range * (if workspace:GetAttribute("LiteMode") == true then C.LiteRange else 1)
	for model, rec in recs do
		local root = model.PrimaryPart
		if not root or not model.Parent then
			continue
		end
		-- pick up what the server moved
		local isPerson = model:FindFirstChildOfClass("Humanoid") ~= nil
		local pivotBase: CFrame
		if isPerson then
			pivotBase = root.CFrame
		else
			local last = rec.set[root]
			if not last or not same(root.CFrame, last) then
				rec.base[root] = root.CFrame
			end
			pivotBase = rec.base[root]
		end
		local pos = pivotBase.Position
		if rec.lastPos then
			local v = (pos - rec.lastPos).Magnitude / math.max(dt, 1 / 240)
			rec.speed += (v - rec.speed) * math.min(1, dt * 6)
		end
		rec.lastPos = pos
		local far = (pos - camPos).Magnitude > range

		-- its Health went down: the recoil
		local hp = model:GetAttribute("Health")
		if typeof(hp) == "number" then
			local was = rec.lastHealth
			if was and hp < was then
				rec.hitAt = now
			end
			rec.lastHealth = hp
		end

		-- a jointed body (MutantRigs.client) moves this one: no wobble and no idle actions here, only the ❗
		local rigged = model:GetAttribute("Rigged") == true
		if rigged and not rec.rigged then
			rec.rigged = true
			for d, cf in rec.base do -- put back where the server left it (undo this script's last wobble)
				if d.Parent and d.Anchored then
					d.CFrame = cf
				end
			end
			rec.action = nil
			bubble(rec, nil)
		end

		local state = stateOf(rec)
		-- a bite counter went up: play the attack move
		if rec.kind.Attack then
			for _, key in rec.kind.Attack do
				local v = model:GetAttribute(key) or 0
				if v ~= rec.attackSeen[key] then
					rec.attackSeen[key] = v
					rec.attackAt = now
					rec.action = nil
				end
			end
		end
		local wasCalm = rec.calm
		rec.calm = state == "Calm"
		if state == "Tell" and rec.tellState ~= "Tell" then
			rec.tellAt = now
		end
		rec.tellState = state
		if wasCalm == true and (state == "Alert" or state == "Tell") then
			rec.alertAt = now
			rec.action = nil
			if not far then
				bubble(rec, "❗", Color3.fromRGB(255, 220, 60))
				Audio.Play("Alert", pos, 1.1 + rng:NextNumber(-0.1, 0.1))
				local mine = rec.alertAt
				task.delay(1.1, function()
					if recs[model] and rec.alertAt == mine then
						bubble(rec, nil)
					end
				end)
			end
		end

		-- next idle action
		if rec.action and now - rec.actionAt > (LENGTH[rec.action] or 1) then
			if rec.action == "Nap" then
				bubble(rec, nil)
			end
			rec.action = nil
		end
		-- a dog on the move (a tame one following you) drops its sit/wag/tilt: those are for when it stops
		if rec.kind.Dog and rec.action and rec.speed > 1.5 then
			rec.action = nil
		end
		if state == "Calm" and not rigged and not rec.action and now >= rec.nextAction and not (rec.kind.Dog and rec.speed > 1.5) then
			rec.nextAction = now + rng:NextNumber(C.Every[1], C.Every[2])
			if not far then
				if isPerson then
					if not rec.kind.NoPersonIdle then
						personIdle(rec)
					end
				else
					local list = rec.kind.Actions or DEFAULT_ACTIONS
					local a = list[rng:NextInteger(1, #list)]
					if rec.kind.Dog and (pos - camPos).Magnitude < C.Dog.TiltNear + 12 and rng:NextNumber() < 0.5 then
						a = "Tilt" -- you are close: it looks at you, head on one side
					end
					rec.action = a
					rec.actionAt = now
					if a == "Nap" then
						bubble(rec, "💤", Color3.fromRGB(190, 220, 255))
					elseif a == "Yawn" then
						Audio.Play("Yawn", pos, 1.3)
					elseif a == "Sniff" then
						Audio.Play("Sniff", pos, 1.2)
					end
				end
			end
		elseif state ~= "Calm" and rec.action == "Nap" then
			bubble(rec, nil)
			rec.action = nil
		end

		if isPerson or far or rigged then
			continue
		end
		-- the wobble on every anchored part
		local off = offsetFor(rec, now, state, pivotBase:PointToObjectSpace(camPos))
		local turn = pivotBase * off
		if now - rec.partsAt > 1 then -- the server adds parts (a mimic's teeth when it shows itself)
			rec.partsAt = now
			table.clear(rec.parts)
			rec.tail = nil
			for _, d in model:GetDescendants() do
				if d:IsA("BasePart") and d.Anchored then
					table.insert(rec.parts, d)
					if d.Name == "Tail" and rec.kind.Dog then
						rec.tail = d
					end
				end
			end
		end
		for _, d in rec.parts do
			if d.Parent and d.Anchored then
				if d ~= root then
					local last = rec.set[d]
					if not last or not same(d.CFrame, last) or not rec.base[d] then
						rec.base[d] = d.CFrame
					end
				end
				local cf = turn * pivotBase:ToObjectSpace(rec.base[d])
				if d == rec.tail and d.Transparency < 1 then -- the block dog's tail (the mesh dog has it built in)
					local happy = if rec.action == "Wag" then 1 elseif state == "Calm" then 0.4 elseif state == "Tell" then 0 else 0.6
					local half = d.Size.Z / 2
					cf = cf * CFrame.new(0, 0, -half) * CFrame.Angles(0, math.sin((now + rec.seed) * 16) * math.rad(C.Dog.TailWag) * happy, 0) * CFrame.new(0, 0, half)
				end
				d.CFrame = cf
				rec.set[d] = d.CFrame
			end
		end
	end
end)
