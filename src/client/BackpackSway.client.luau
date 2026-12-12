--!strict
-- The worn backpack bounces and sways (brother A 2026-12-12: "make backpacks ... feel more realistic"). Look only, on
-- this client: every pack tagged "WornBackpack" (BackpackService) gets a small spring that lags behind its body's
-- speed-ups (walk bob, run, jump, land, roll, swim) and tilts on turns; a fuller bag sits lower and bounces heavier
-- (owner's BagUsed / BagSlots). Writes the pack Weld's C0 from its "BaseC0" attribute; packs far from the camera sit
-- still. Tunables: Config.BACKPACK_FIT.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local FIT = Config.BACKPACK_FIT

type Entry = {
	pack: BasePart,
	weld: Weld,
	torso: BasePart,
	base: CFrame,
	pivot: number,
	bs: number,
	owner: Player?,
	p: Vector3, -- spring offset (torso space)
	v: Vector3,
	lastPos: Vector3?,
	lastVel: Vector3?,
	acc: Vector3, -- smoothed body acceleration (torso space)
	lastLook: Vector3?,
	turn: number, -- smoothed turn speed (radians/second, + = left)
	asleep: boolean,
}

local entries: { [BasePart]: Entry } = {}

local function add(inst: Instance)
	if not inst:IsA("BasePart") then
		return
	end
	-- The tag can arrive before the pack's children and parents: wait a moment for them.
	local weld = inst:WaitForChild("PackWeld", 5)
	if inst.Parent == nil or (inst.Parent and inst.Parent.Parent == nil) then
		task.wait()
	end
	local base = inst:GetAttribute("BaseC0")
	if not weld or not weld:IsA("Weld") or typeof(base) ~= "CFrame" or not CollectionService:HasTag(inst, "WornBackpack") then
		return
	end
	local torso = weld.Part0
	for _ = 1, 50 do -- Part0 is set once the torso has replicated too
		if torso then
			break
		end
		task.wait(0.1)
		torso = weld.Part0
	end
	if not torso or not inst:IsDescendantOf(workspace) then
		return
	end
	local char = inst.Parent and inst.Parent.Parent -- Pack -> WornBackpack model -> character
	local pivot = inst:GetAttribute("PivotY")
	local bs = inst:GetAttribute("BodyScale")
	entries[inst] = {
		pack = inst,
		weld = weld,
		torso = torso,
		base = base,
		pivot = if typeof(pivot) == "number" then pivot else 1,
		bs = if typeof(bs) == "number" then bs else 1,
		owner = if char and char:IsA("Model") then Players:GetPlayerFromCharacter(char) else nil,
		p = Vector3.zero,
		v = Vector3.zero,
		acc = Vector3.zero,
		turn = 0,
		asleep = false,
	}
end

CollectionService:GetInstanceAddedSignal("WornBackpack"):Connect(function(inst)
	task.spawn(add, inst)
end)
CollectionService:GetInstanceRemovedSignal("WornBackpack"):Connect(function(inst)
	entries[inst :: BasePart] = nil
end)
for _, inst in CollectionService:GetTagged("WornBackpack") do
	task.spawn(add, inst)
end

local STEP = 1 / 120
local function fullness(owner: Player?): number
	if not owner then
		return 0
	end
	local used, slots = owner:GetAttribute("BagUsed"), owner:GetAttribute("BagSlots")
	if typeof(used) == "number" and typeof(slots) == "number" and slots > 0 then
		return math.clamp(used / slots, 0, 1)
	end
	return 0
end

RunService.RenderStepped:Connect(function(dt: number)
	local cam = workspace.CurrentCamera
	if not cam or dt <= 0 then
		return
	end
	dt = math.min(dt, 1 / 20)
	local camPos = cam.CFrame.Position
	for pack, e in entries do
		if not pack.Parent or not e.torso.Parent then
			entries[pack] = nil
			continue
		end
		local tcf = e.torso.CFrame
		local pos = tcf.Position
		local fill = fullness(e.owner)
		local rest = e.base * CFrame.new(0, -FIT.FullLower * e.bs * fill, 0)
		if (pos - camPos).Magnitude > FIT.SwayRange then
			if not e.asleep then
				e.asleep = true
				e.p, e.v, e.lastPos, e.lastVel, e.lastLook = Vector3.zero, Vector3.zero, nil, nil, nil
				e.weld.C0 = rest
			end
			continue
		end
		e.asleep = false

		-- Body acceleration in torso space, smoothed (and capped so a teleport is only a small jolt).
		local vel = if e.lastPos then (pos - e.lastPos) / dt else Vector3.zero
		local a = if e.lastVel then (vel - e.lastVel) / dt else Vector3.zero
		if vel.Magnitude > 120 then -- teleport / respawn
			vel, a = Vector3.zero, Vector3.zero
		end
		if a.Magnitude > 300 then
			a = a.Unit * 300
		end
		e.lastPos, e.lastVel = pos, vel
		local blend = 1 - math.exp(-dt / 0.04)
		e.acc = e.acc:Lerp(tcf:VectorToObjectSpace(a), blend)

		-- Turn speed from the look direction (flat).
		local look = Vector3.new(tcf.LookVector.X, 0, tcf.LookVector.Z)
		local turnNow = 0
		if e.lastLook and look.Magnitude > 0.01 then
			local l0 = e.lastLook :: Vector3
			turnNow = math.atan2(l0:Cross(look).Y, l0:Dot(look)) / dt
		end
		e.lastLook = if look.Magnitude > 0.01 then look.Unit else nil
		e.turn += (math.clamp(turnNow, -12, 12) - e.turn) * (1 - math.exp(-dt / 0.1))

		-- Spring (semi-implicit Euler at a fixed small step: same feel at 30 or 240 fps).
		local k = FIT.Stiffness * (1 + (FIT.FullStiffness - 1) * fill)
		local c = 2 * FIT.Damping * math.sqrt(k)
		local push = -e.acc * FIT.Inertia * (1 + (FIT.FullInertia - 1) * fill) * 0.001 * k
		local n = math.clamp(math.ceil(dt / STEP), 1, 8)
		local h = dt / n
		local p, v = e.p, e.v
		for _ = 1, n do
			v += (push - p * k - v * c) * h
			p += v * h
		end
		local maxO = FIT.MaxOffset * e.bs
		if p.Magnitude > maxO then
			p = p.Unit * maxO
			v *= 0.5
		end
		e.p, e.v = p, v

		-- Tilt from the swing (pivot at the pack top) plus a lean on turns.
		local tilt = math.rad(FIT.TiltPerStud) / e.bs
		local roll = math.rad(math.clamp(e.turn * FIT.TurnTilt, -FIT.MaxTurnTilt, FIT.MaxTurnTilt))
		local rot = CFrame.Angles(-p.Z * tilt, 0, p.X * tilt + roll)
		-- p is in torso space; the pack is turned (Yaw) inside base, so move it before the base turn.
		local pivotTorso = CFrame.new(rest.Position + Vector3.new(0, e.pivot, 0))
		e.weld.C0 = pivotTorso * rot * CFrame.new(p) * pivotTorso:Inverse() * rest
	end
end)
