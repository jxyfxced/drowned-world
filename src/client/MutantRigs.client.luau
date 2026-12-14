--!strict
-- Mutants with real joints (brother A 2026-12-12: "animals/enemies seem stiff ... give bones / bring to life"; "all
-- fights are boring"). Looks only, on each client (Config.CREATURE_RIGS). For a mutant whose Line/Stage maps to a
-- jointed body (Shared.Rigs.CreatureParts), the server's one-piece mesh is hidden here only (LocalTransparencyModifier;
-- the server's hit box, Health and every decision stay) and a JointRig body follows the server root, sized to the
-- stage's Config Size and driven by its State (Idle / Chase / Tell / Evolve / Beaten / Latch), how fast it moves,
-- Health drops (the hit recoil) and the Strike counter (the attack). Deeplings show red eyes and a tint while they
-- attack (instead of the server's EvilMesh swap, which is hidden here). Highlights the server or CreatureHurt put on
-- the mutant are moved onto the rig, so the red tell glow and the white hit flash show on the moving body.
-- CreatureLife skips rigged mutants (attribute Rigged, set here, local only) so they don't sway twice.
-- Phones: one Heartbeat loop, one workspace:BulkMoveTo a frame; only rigs within Range (half with LiteMode) animate,
-- at most MaxAnimated (the nearest); the rest hold their last pose and only follow the body when it moves.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local CreatureParts = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Rigs"):WaitForChild("CreatureParts"))
local JointRig = require(script.Parent:WaitForChild("JointRig"))
local Audio = require(script.Parent:WaitForChild("Audio"))

local C = Config.CREATURE_RIGS
local M = Config.MUTANTS
local camera = workspace.CurrentCamera

if not C.Enabled then
	return
end

local holder = Instance.new("Folder") -- made on this client only: never seen by the server or other players
holder.Name = "CreatureRigs"
holder.Parent = workspace

type Rec = {
	model: Model,
	rig: JointRig.Rig,
	body: BasePart,
	kind: string,
	evilLine: boolean,
	yOff: CFrame, -- root middle -> rig middle (feet on the same ground)
	lastPos: Vector3?,
	speed: number,
	lastHealth: number?,
	strikes: number,
	hitAt: number,
	attackAt: number,
	state: string,
	stateAt: number,
	lastRigCF: CFrame?,
	posed: boolean,
	conns: { RBXScriptConnection },
}

local recs: { [Model]: Rec } = {}

local function lite(): boolean
	return workspace:GetAttribute("LiteMode") == true
end

local function keyFor(model: Model): (string?, Vector3?)
	local line = model:GetAttribute("Line")
	local stage = model:GetAttribute("Stage")
	if typeof(line) ~= "string" or typeof(stage) ~= "number" then
		return nil, nil
	end
	local keys = (C.Lines :: { [string]: { string } })[line]
	local lineDef = (M.Lines :: any)[line]
	local def = lineDef and lineDef.Stages and lineDef.Stages[stage]
	if not keys or not keys[stage] or not def or typeof(def.Size) ~= "Vector3" then
		return nil, nil
	end
	return keys[stage], def.Size :: Vector3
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
	if rec.body.Parent then
		rec.body.LocalTransparencyModifier = 0
	end
end

local function moveHighlight(rec: Rec, inst: Instance)
	if inst:IsA("Highlight") then
		inst.Adornee = rec.rig.model
	end
end

local function add(model: Model)
	if recs[model] or not model:IsA("Model") then
		return
	end
	local key, size = keyFor(model)
	if not key or not size then
		return
	end
	local body = model:FindFirstChild("Body") or model:WaitForChild("Body", 5)
	if not body or not body:IsA("BasePart") or not model.Parent or recs[model] then
		return
	end
	local parts = CreatureParts[key]
	if not parts then
		return
	end
	-- one size for the whole body: the middle of the three stretches from its generation size to the stage's size
	local r = size / parts.Size
	local scale = (r.X * r.Y * r.Z) ^ (1 / 3)
	local rig = JointRig.Build(key, scale)
	if not rig then
		return
	end
	local line = model:GetAttribute("Line")
	local rec: Rec = {
		model = model,
		rig = rig,
		body = body,
		kind = rig.kind,
		evilLine = typeof(line) == "string" and (C.EvilLines :: { [string]: boolean })[line] == true,
		yOff = CFrame.new(0, -size.Y / 2 + parts.Size.Y * scale / 2, 0),
		speed = 0,
		lastHealth = model:GetAttribute("Health") :: number?,
		strikes = (model:GetAttribute("Strike") :: number?) or 0,
		hitAt = -100,
		attackAt = -100,
		state = (model:GetAttribute("State") :: string?) or "Idle",
		stateAt = os.clock(),
		posed = false,
		conns = {},
	}
	recs[model] = rec
	body.LocalTransparencyModifier = 1 -- the one-piece look, hidden on this client only
	model:SetAttribute("Rigged", true) -- CreatureLife: leave this one to the rig
	rig.model.Parent = holder
	for _, d in model:GetDescendants() do
		moveHighlight(rec, d)
	end
	table.insert(rec.conns, model.DescendantAdded:Connect(function(d)
		moveHighlight(rec, d)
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
	local folder = workspace:WaitForChild("Mutants", math.huge)
	for _, c in folder:GetChildren() do
		if c:IsA("Model") then
			task.spawn(add, c)
		end
	end
	folder.ChildAdded:Connect(function(c)
		if c:IsA("Model") then
			add(c)
		end
	end)
	folder.ChildRemoved:Connect(function(c)
		if c:IsA("Model") then
			drop(c)
		end
	end)
end)

local near: { Rec } = {}
local nearDist: { [Rec]: number } = {}
local bulkParts: { BasePart } = {}
local bulkCFs: { CFrame } = {}

local function same(a: CFrame, b: CFrame): boolean
	return (a.Position - b.Position).Magnitude < 1e-3 and a.LookVector:Dot(b.LookVector) > 0.99999 and a.UpVector:Dot(b.UpVector) > 0.99999
end

-- one params table for every Pose call (no table made per creature per frame)
local params: JointRig.Params = { speed = 0, hitAt = -100, attackAt = -100, stateAt = 0 }
-- sounds: a calm habit is heard only close by and at most one every HabitSoundGap seconds (25 raccoons yawning at
-- once is noise); the tell growl at most one every TellSoundGap (a pack winding up together)
local nextHabitSound = 0
local nextTellSound = 0

local function push(rig: JointRig.Rig)
	for i, p in rig.parts do
		table.insert(bulkParts, p)
		table.insert(bulkCFs, rig.cframes[i])
	end
end

RunService.Heartbeat:Connect(function(dt: number)
	if next(recs) == nil then
		return
	end
	local now = os.clock()
	local camPos = camera.CFrame.Position
	local range = C.Range * (if lite() then C.LiteRange else 1)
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
		-- how fast it moves (flat), smoothed
		if rec.lastPos then
			local d = pos - rec.lastPos
			local v = Vector3.new(d.X, 0, d.Z).Magnitude / math.max(dt, 1 / 240)
			rec.speed += (math.min(v, 40) - rec.speed) * math.min(1, dt * 8)
		end
		rec.lastPos = pos
		-- what the server says: state, health drops (hit), the strike counter (attack)
		local st = model:GetAttribute("State")
		local state = if typeof(st) == "string" then st else "Idle"
		local dist = (pos - camPos).Magnitude
		if state ~= rec.state then
			rec.state = state
			rec.stateAt = now
			-- crabs already click on the tell (HitSounds): only the others growl here
			if (state == "Tell" or state == "Crouch") and rec.kind ~= "Crab" and dist < C.SoundRange and now >= nextTellSound then
				nextTellSound = now + C.TellSoundGap
				Audio.Play("Growl", pos, 1.25 / math.sqrt(rec.rig.heavy))
			end
		end
		local hpv = model:GetAttribute("Health")
		if typeof(hpv) == "number" then
			if rec.lastHealth and hpv < rec.lastHealth then
				rec.hitAt = now
			end
			rec.lastHealth = hpv
		end
		local sv = model:GetAttribute("Strike")
		if typeof(sv) == "number" and sv ~= rec.strikes then
			rec.strikes = sv
			rec.attackAt = now
		end
		if rec.evilLine then
			JointRig.SetEvil(rec.rig, state == "Chase" or state == "Tell" or state == "Latch")
		end
		if rec.body.LocalTransparencyModifier < 1 then
			rec.body.LocalTransparencyModifier = 1
		end
		if dist <= range or not rec.posed then
			table.insert(near, rec)
			nearDist[rec] = if dist <= range then dist else math.huge
		elseif rec.lastRigCF == nil or not same(rec.lastRigCF :: CFrame, rootCF) then
			-- far: hold the last pose, just follow the body
			rec.lastRigCF = rootCF
			JointRig.Follow(rec.rig, rootCF * rec.yOff)
			push(rec.rig)
		end
	end
	-- the nearest MaxAnimated animate; the rest just follow
	if #near > C.MaxAnimated then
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
		if i <= C.MaxAnimated or not rec.posed then
			rec.posed = true
			rec.lastRigCF = rootCF
			params.speed = rec.speed
			params.hitAt = rec.hitAt
			params.attackAt = rec.attackAt
			params.stateAt = rec.stateAt
			local started = JointRig.Pose(rec.rig, rigCF, rec.state, now, dt, params)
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
