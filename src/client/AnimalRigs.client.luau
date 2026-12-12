--!strict
-- Animals with real joints (brother A 2026-12-12: "animals/enemies seem stiff ... give bones / bring to life with
-- personalities"). Looks only, on each client (Config.CREATURE_RIGS); the server keeps every hit box, state and decision.
--   * Stray dogs (workspace.Dogs, DogService): the server's one-piece mesh / blocks are hidden on this client only
--     (LocalTransparencyModifier; the Collar stays) and a jointed Dog (JointRig) stands on the same feet, sized by its
--     Kind Scale. Personality: the tail wags (much faster when tame or smelling your fish), sniffs, shakes, yawns,
--     scratches, tilts its head at you, turns its head to watch you when you are close, sits when you stop (tame), a
--     play bow and a happy hop (tame). Growl (the tell) = a low crouch, head down, tail stiff, trembling, and the
--     server's red eyes glow on the jointed head. Chase / Attack = a run; a bite = a lunge; Flee = tail tucked.
--   * The gator (tag CREATURE_RIGS.GatorTag, GatorLook.Build): the one-piece mesh and the server's eyes are hidden; a
--     jointed Gator, long and low, sits on the hit box. Float = a log, only eyes and back out of the water, a slow tail
--     sway (and now and then a gape); Swim = big tail sweeps, legs tucked; Lunge = jaw wide open then SNAP, front legs
--     out of the water; Bonked = jaw hanging, legs paddling, dazed. The server's eye colour (yellow calm, red = the
--     tell) and size are copied onto the jointed eyes; the server still rolls, dips and rears the whole body.
-- Highlights put on these models (the hit flash) are moved onto the jointed body. Attribute Rigged (local) makes
-- CreatureLife leave them alone.
-- Phones: one Heartbeat loop, one workspace:BulkMoveTo a frame; only rigs within Range (half with LiteMode) animate,
-- at most AnimalMaxAnimated (the nearest); the rest hold their last pose and only follow the body when it moves.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local CreatureParts = require(Shared:WaitForChild("Rigs"):WaitForChild("CreatureParts"))
local JointRig = require(script.Parent:WaitForChild("JointRig"))
local BlenderSkin = require(script.Parent:WaitForChild("BlenderSkin"))
local Audio = require(script.Parent:WaitForChild("Audio"))

local C = Config.CREATURE_RIGS
local D = Config.DOGS
local G = Config.GATOR_LOOK
local camera = workspace.CurrentCamera
local player = Players.LocalPlayer

if not C.Enabled then
	return
end

local holder = Instance.new("Folder") -- made on this client only
holder.Name = "AnimalRigs"
holder.Parent = workspace

type Rec = {
	model: Model,
	rig: JointRig.Rig,
	body: BasePart,
	isDog: boolean,
	yOff: CFrame, -- root middle -> rig middle
	hidden: { BasePart }, -- the server's look, hidden on this client
	serverEyes: { BasePart },
	eyeColor: Color3?,
	eyeSize: number?,
	angry: boolean,
	lastPos: Vector3?,
	speed: number,
	lastHealth: number?,
	strikes: number,
	hitAt: number,
	attackAt: number,
	state: string, -- the server's state
	stateAt: number,
	lastRigCF: CFrame?,
	posed: boolean,
	conns: { RBXScriptConnection },
}

local recs: { [Model]: Rec } = {}

local function lite(): boolean
	return workspace:GetAttribute("LiteMode") == true
end

local function strikesOf(model: Model): number
	local a = model:GetAttribute("Bites")
	local b = model:GetAttribute("AttackBites")
	return (if typeof(a) == "number" then a else 0) + (if typeof(b) == "number" then b else 0)
end

local function drop(model: Model)
	local rec = recs[model]
	if not rec then
		return
	end
	recs[model] = nil
	for _, c in rec.conns do
		c:Disconnect()
	end
	rec.rig.model:Destroy()
	for _, p in rec.hidden do
		if p.Parent then
			p.LocalTransparencyModifier = 0
		end
	end
	if model.Parent then -- still here (the tag was taken off): CreatureLife may move it again
		model:SetAttribute("Rigged", nil)
	end
end

-- What of the server's model this client hides (the jointed body replaces it; hit boxes still work). The Collar stays.
local function takeOver(rec: Rec, d: Instance)
	if d:IsA("Highlight") then
		d.Adornee = rec.rig.model
	elseif d:IsA("BasePart") and (d.Name ~= "Collar" or (rec.isDog and BlenderSkin.For("Dog") ~= nil)) then
		-- the Collar block stays unless the Blender dog (which wears its own collar, BlenderSkin) is there
		if not table.find(rec.hidden, d) then
			table.insert(rec.hidden, d)
			d.LocalTransparencyModifier = 1
		end
		if d.Name == "Eye" or d.Name == "EyeL" or d.Name == "EyeR" then
			table.insert(rec.serverEyes, d)
		end
	end
end

local function add(inst: Instance, isDog: boolean)
	if not inst:IsA("Model") then
		return
	end
	local model = inst :: Model
	if recs[model] then
		return
	end
	local body = model:FindFirstChild("Body") or model:WaitForChild("Body", 5)
	if not body or not body:IsA("BasePart") or not model.Parent or recs[model] then
		return
	end
	local key = if isDog then "Dog" else "Gator"
	local parts = CreatureParts[key]
	if not parts then
		return
	end
	local scale: number
	local stretch: Vector3? = nil
	local yOff: CFrame
	if isDog then
		local kindRow = D.Kinds[(model:GetAttribute("Kind") :: string?) or ""]
		local ks = if kindRow then kindRow.Scale else 1
		scale = C.DogLength * ks / parts.Size.Z
		-- feet on the server's feet: the bottom of its Leg blocks (they stay as the fallback look, scaled with the
		-- hound by ScaleTo); the pivot (PivotOffset, at the feet) only if no legs came yet
		local feet: number? = nil
		for _, d in model:GetChildren() do
			if d:IsA("BasePart") and d.Name == "Leg" then
				local y = body.CFrame:PointToObjectSpace(d.Position).Y - d.Size.Y / 2
				if feet == nil or y < (feet :: number) then
					feet = y
				end
			end
		end
		yOff = CFrame.new(0, (feet or body.PivotOffset.Position.Y) + parts.Size.Y * scale / 2, 0)
	else
		stretch = C.GatorStretch
		scale = G.Size.Z / (parts.Size.Z * C.GatorStretch.Z)
		yOff = CFrame.new(0, C.GatorRaise, 0)
	end
	local rig = JointRig.Build(key, scale, stretch)
	if not rig then
		return
	end
	if isDog then
		-- the Blender skin's look per kind (BlenderSkin: Variant = its tint, CollarColor = its collar)
		local kind = model:GetAttribute("Kind")
		rig.model:SetAttribute("Variant", kind)
		local kindRow = D.Kinds[(kind :: string?) or ""]
		if kindRow and kindRow.Collar then
			rig.model:SetAttribute("CollarColor", kindRow.Collar)
		end
	end
	local st = model:GetAttribute("State")
	local rec: Rec = {
		model = model,
		rig = rig,
		body = body,
		isDog = isDog,
		yOff = yOff,
		hidden = {},
		serverEyes = {},
		angry = false,
		speed = 0,
		lastHealth = model:GetAttribute("Health") :: number?,
		strikes = strikesOf(model),
		hitAt = -100,
		attackAt = -100,
		state = if typeof(st) == "string" then st else "",
		stateAt = os.clock(),
		posed = false,
		conns = {},
	}
	recs[model] = rec
	model:SetAttribute("Rigged", true) -- CreatureLife: leave this one to the rig (local only)
	rig.model.Parent = holder
	for _, d in model:GetDescendants() do
		takeOver(rec, d)
	end
	table.insert(rec.conns, model.DescendantAdded:Connect(function(d)
		takeOver(rec, d)
	end))
	table.insert(rec.conns, model.Destroying:Connect(function()
		drop(model)
	end))
	table.insert(rec.conns, model.AncestryChanged:Connect(function()
		if not model:IsDescendantOf(workspace) then
			drop(model)
		end
	end))
end

task.spawn(function()
	local folder = workspace:WaitForChild("Dogs", math.huge)
	for _, c in folder:GetChildren() do
		task.spawn(add, c, true)
	end
	folder.ChildAdded:Connect(function(c)
		add(c, true)
	end)
	folder.ChildRemoved:Connect(function(c)
		if c:IsA("Model") then
			drop(c)
		end
	end)
end)

for _, g in CollectionService:GetTagged(C.GatorTag) do
	task.spawn(add, g, false)
end
CollectionService:GetInstanceAddedSignal(C.GatorTag):Connect(function(g)
	add(g, false)
end)
CollectionService:GetInstanceRemovedSignal(C.GatorTag):Connect(function(g)
	if g:IsA("Model") then
		drop(g)
	end
end)

-- The server's state -> the jointed body's state.
local DOG_STATE: { [string]: string } = {
	Idle = "Idle", Stay = "Idle", Follow = "Idle", Sniff = "Sniff", Growl = "Tell", Chase = "Chase", Attack = "Chase",
	Flee = "Flee",
}
local GATOR_STATE: { [string]: string } = { Float = "Idle", Swim = "Swim", Lunge = "Lunge", Bonked = "Bonked" }

local near: { Rec } = {}
local nearDist: { [Rec]: number } = {}
local bulkParts: { BasePart } = {}
local bulkCFs: { CFrame } = {}

local function same(a: CFrame, b: CFrame): boolean
	return (a.Position - b.Position).Magnitude < 1e-3 and a.LookVector:Dot(b.LookVector) > 0.99999 and a.UpVector:Dot(b.UpVector) > 0.99999
end

local params: JointRig.Params = { speed = 0, hitAt = -100, attackAt = -100, stateAt = 0 }
local nextHabitSound = 0
local nextGatorSound = 0

local function push(rig: JointRig.Rig)
	for i, p in rig.parts do
		table.insert(bulkParts, p)
		table.insert(bulkCFs, rig.cframes[i])
	end
end

local function gatorSound(name: string, pos: Vector3, dist: number, pitch: number, now: number)
	if dist < C.SoundRange and now >= nextGatorSound then
		nextGatorSound = now + C.TellSoundGap
		Audio.Play(name, pos, pitch)
	end
end

-- The eyes: whatever the server shows (a dog's red eyes while it growls / chases; the gator's yellow or red).
local function eyes(rec: Rec)
	local color: Color3? = nil
	local size: number? = nil
	for _, e in rec.serverEyes do
		if e.Parent and (not rec.isDog or e.Transparency < 1) then
			color = e.Color
			size = if rec.isDog then nil else e.Size.X
			break
		end
	end
	if not rec.isDog and not color then
		color, size = G.EyeCalm, G.EyeSize
	end
	if color ~= rec.eyeColor or size ~= rec.eyeSize then
		rec.eyeColor, rec.eyeSize = color, size
		JointRig.SetEyes(rec.rig, color, size)
	end
end

RunService.Heartbeat:Connect(function(dt: number)
	if next(recs) == nil then
		return
	end
	local now = os.clock()
	local serverNow = workspace:GetServerTimeNow()
	local camPos = camera.CFrame.Position
	local range = C.Range * (if lite() then C.LiteRange else 1)
	local character = player.Character
	local myRoot = character and character:FindFirstChild("HumanoidRootPart")
	local myPos = if myRoot and myRoot:IsA("BasePart") then myRoot.Position else nil
	table.clear(near)
	table.clear(nearDist)
	table.clear(bulkParts)
	table.clear(bulkCFs)
	for model, rec in recs do
		local root = model.PrimaryPart
		if not root then
			continue
		end
		local rootCF = root.CFrame
		local pos = rootCF.Position
		if rec.lastPos then
			local d = pos - rec.lastPos
			local v = Vector3.new(d.X, 0, d.Z).Magnitude / math.max(dt, 1 / 240)
			rec.speed += (math.min(v, 40) - rec.speed) * math.min(1, dt * 8)
		end
		rec.lastPos = pos
		local dist = (pos - camPos).Magnitude
		local st = model:GetAttribute("State")
		local state = if typeof(st) == "string" then st else ""
		if state ~= rec.state then
			rec.state = state
			local at = model:GetAttribute("StateAt") -- the gator stamps server time
			rec.stateAt = if typeof(at) == "number" then now - math.max(0, serverNow - at) else now
			if not rec.isDog then
				if state == "Lunge" then
					gatorSound("Splash", pos, dist, 0.8, now)
				elseif state == "Bonked" then
					gatorSound("Splash", pos, dist, 0.6, now)
				end
			end
		end
		if not rec.isDog then
			local angry = model:GetAttribute("Angry") == true
			if angry and not rec.angry then -- the tell: red eyes and a hiss
				gatorSound("Hiss", pos, dist, 0.7, now)
			end
			rec.angry = angry
		end
		local hpv = model:GetAttribute("Health")
		if typeof(hpv) == "number" then
			if rec.lastHealth and hpv < rec.lastHealth then
				rec.hitAt = now
			end
			rec.lastHealth = hpv
		end
		local sv = strikesOf(model)
		if sv ~= rec.strikes then
			rec.strikes = sv
			rec.attackAt = now
		end
		eyes(rec)
		for _, p in rec.hidden do
			if p.LocalTransparencyModifier < 1 then
				p.LocalTransparencyModifier = 1
			end
		end
		if dist <= range or not rec.posed then
			table.insert(near, rec)
			nearDist[rec] = if dist <= range then dist else math.huge
		elseif rec.lastRigCF == nil or not same(rec.lastRigCF :: CFrame, rootCF) then
			rec.lastRigCF = rootCF
			JointRig.Follow(rec.rig, rootCF * rec.yOff)
			push(rec.rig)
		end
	end
	if #near > C.AnimalMaxAnimated then
		table.sort(near, function(a: Rec, b: Rec): boolean
			return nearDist[a] < nearDist[b]
		end)
	end
	for i, rec in near do
		local root = rec.model.PrimaryPart
		if not root then
			continue
		end
		local rootCF = root.CFrame
		local rigCF = rootCF * rec.yOff
		if i <= C.AnimalMaxAnimated or not rec.posed then
			rec.posed = true
			rec.lastRigCF = rootCF
			local state = if rec.isDog then (DOG_STATE[rec.state] or "Idle") else (GATOR_STATE[rec.state] or "Idle")
			if rec.state == "Attack" and rec.model:GetAttribute("Prey") == nil then
				state = "Idle" -- Attack mode with nothing to bite only follows its owner (DogService)
			end
			params.speed = rec.speed
			params.hitAt = rec.hitAt
			params.attackAt = rec.attackAt
			params.stateAt = rec.stateAt
			params.happy = rec.isDog and rec.model:GetAttribute("Owner") ~= nil
			params.lookYaw = nil
			if rec.isDog and myPos and (state == "Idle" or state == "Sniff") then
				local rel = rootCF:PointToObjectSpace(myPos)
				if Vector3.new(rel.X, 0, rel.Z).Magnitude < C.LookRange then
					params.lookYaw = math.deg(math.atan2(-rel.X, -rel.Z))
				end
			end
			local started = JointRig.Pose(rec.rig, rigCF, state, now, dt, params)
			if started and now >= nextHabitSound and nearDist[rec] <= C.HabitSoundRange then
				local sound = (C.HabitSounds :: { [string]: string })[started]
				if sound then
					nextHabitSound = now + C.HabitSoundGap
					Audio.Play(sound, rootCF.Position, 1.2 / math.sqrt(rec.rig.heavy))
				end
			end
			push(rec.rig)
		elseif rec.lastRigCF == nil or not same(rec.lastRigCF :: CFrame, rootCF) then
			rec.lastRigCF = rootCF
			JointRig.Follow(rec.rig, rigCF)
			push(rec.rig)
		end
	end
	if #bulkParts > 0 then
		workspace:BulkMoveTo(bulkParts, bulkCFs, Enum.BulkMoveMode.FireCFrameChanged)
	end
end)
