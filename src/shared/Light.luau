--!strict
-- Where it is light around a raft (brother A 2026-12-09: "your first light gives you your original perimeter and the
-- torches give smaller ones, protecting the dark parts of the boat"). Used by the server (MimicService: mimics stay in
-- the dark) and the client (LightView: the rings). Two kinds of circle:
--   the campfire's, round the raft core, radius = raft attribute "SafeRadius" (LightService; 0 when the fire is out);
--   one round every floor with a "Torch" attribute, radius = Config.TORCH_KINDS[kind].Radius.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))

local Light = {}

export type Circle = { centre: Vector3, radius: number, fire: boolean }

local function flat(v: Vector3): Vector3
	return Vector3.new(v.X, 0, v.Z)
end

function Light.Circles(raft: Model): { Circle }
	local list: { Circle } = {}
	local ox, oz = raft:GetAttribute("OriginX"), raft:GetAttribute("OriginZ")
	local r = raft:GetAttribute("SafeRadius")
	if typeof(ox) == "number" and typeof(oz) == "number" and typeof(r) == "number" and r > 0 then
		table.insert(list, { centre = Vector3.new(ox, 0, oz), radius = r, fire = true })
	end
	for _, piece in raft:GetChildren() do
		local kind = piece:GetAttribute("Torch")
		if typeof(kind) == "string" and piece:IsA("BasePart") then
			local info = Config.TORCH_KINDS[kind]
			if info then
				table.insert(list, { centre = flat(piece.Position), radius = info.Radius, fire = false })
			end
		end
	end
	-- Burning flares from a Flare Gun (GunService: workspace.Flares, attribute Raft = this raft's name). Counted like the
	-- campfire's circle (fire = true): they light the dark for a while but never seal the raft like torches.
	local flares = workspace:FindFirstChild("Flares")
	if flares then
		for _, f in flares:GetChildren() do
			if f:IsA("BasePart") and f:GetAttribute("Raft") == raft.Name then
				local r = f:GetAttribute("Radius") -- the raft Flare Launcher lights wider (DECK_DEFENSE)
				table.insert(list, { centre = flat(f.Position), radius = if typeof(r) == "number" then r else Config.GUNS.FlareRadius, fire = true })
			end
		end
	end
	return list
end

-- Floors on the raft's outside edge (a side with no floor next to it).
function Light.EdgePieces(raft: Model): { BasePart }
	local at: { [string]: boolean } = {}
	local pieces = {}
	for _, c in raft:GetChildren() do
		local gx, gz = c:GetAttribute("GridX"), c:GetAttribute("GridZ")
		if c:IsA("BasePart") and typeof(gx) == "number" and typeof(gz) == "number" then
			at[`{gx},{gz}`] = true
			table.insert(pieces, c)
		end
	end
	local edge = {}
	for _, c in pieces do
		local gx, gz = c:GetAttribute("GridX") :: number, c:GetAttribute("GridZ") :: number
		if not (at[`{gx + 1},{gz}`] and at[`{gx - 1},{gz}`] and at[`{gx},{gz + 1}`] and at[`{gx},{gz - 1}`]) then
			table.insert(edge, c)
		end
	end
	return edge
end

-- Torches all the way round (brother A 2026-12-10: "once completely around base random enemies can't get in, unless
-- the raiders come on their boats"): every edge floor is inside a torch / lantern circle (a little give, so a torch
-- on every other edge floor does it). Only torches count, not the campfire.
function Light.TorchesAround(raft: Model): boolean
	local torches = {}
	for _, c in Light.Circles(raft) do
		if not c.fire then
			table.insert(torches, c)
		end
	end
	if #torches == 0 then
		return false
	end
	for _, piece in Light.EdgePieces(raft) do
		local p = flat(piece.Position)
		local covered = false
		for _, c in torches do
			if (p - c.centre).Magnitude <= c.radius + Config.LIGHT_SEAL_GIVE then
				covered = true
				break
			end
		end
		if not covered then
			return false
		end
	end
	return true
end

-- Is this spot inside any light circle? (circles: pass Light.Circles(raft) when checking many spots)
function Light.IsLit(raft: Model, pos: Vector3, circles: { Circle }?): boolean
	for _, c in circles or Light.Circles(raft) do
		if (flat(pos) - c.centre).Magnitude <= c.radius then
			return true
		end
	end
	return false
end

-- If pos is inside a circle: the nearest point just outside that circle (gap studs out); else nil.
function Light.PushOut(raft: Model, pos: Vector3, gap: number, circles: { Circle }?): Vector3?
	local list = circles or Light.Circles(raft)
	local p = flat(pos)
	for _ = 1, 3 do -- a push out of one circle can land in another: a few tries
		local moved = false
		for _, c in list do
			local d = p - c.centre
			if d.Magnitude < c.radius + gap then
				local dir = if d.Magnitude > 1e-3 then d.Unit else Vector3.new(1, 0, 0)
				p = c.centre + dir * (c.radius + gap)
				moved = true
			end
		end
		if not moved then
			break
		end
	end
	if (p - flat(pos)).Magnitude < 1e-3 then
		return nil
	end
	return Vector3.new(p.X, pos.Y, p.Z)
end

-- The base outline (brother A 2026-12-10: "bigger outline for base perimeter that expands when crafting wooden floors
-- complete row"): the biggest full rectangle of floors grown out from the core one row or column at a time (a side
-- grows only when its whole new row is built), padded with water. Returns the world rectangle (min/max X and Z).
export type Rect = { minX: number, maxX: number, minZ: number, maxZ: number }
function Light.BaseRect(raft: Model, pad: number): Rect?
	local at: { [string]: BasePart } = {}
	local core: BasePart? = nil
	for _, c in raft:GetChildren() do
		local gx, gz = c:GetAttribute("GridX"), c:GetAttribute("GridZ")
		if c:IsA("BasePart") and typeof(gx) == "number" and typeof(gz) == "number" then
			at[`{gx},{gz}`] = c
			if gx == 0 and gz == 0 then
				core = c
			end
		end
	end
	if not core then
		return nil
	end
	local x0, x1, z0, z1 = 0, 0, 0, 0
	local function full(ax: number, bx: number, az: number, bz: number): boolean
		for x = ax, bx do
			for z = az, bz do
				if not at[`{x},{z}`] then
					return false
				end
			end
		end
		return true
	end
	local grew = true
	while grew do
		grew = false
		if full(x1 + 1, x1 + 1, z0, z1) then x1 += 1; grew = true end
		if full(x0 - 1, x0 - 1, z0, z1) then x0 -= 1; grew = true end
		if full(x0, x1, z1 + 1, z1 + 1) then z1 += 1; grew = true end
		if full(x0, x1, z0 - 1, z0 - 1) then z0 -= 1; grew = true end
	end
	local a, b = at[`{x0},{z0}`], at[`{x1},{z1}`]
	local half = core.Size.X / 2 + pad
	local ax, bx = math.min(a.Position.X, b.Position.X), math.max(a.Position.X, b.Position.X)
	local az, bz = math.min(a.Position.Z, b.Position.Z), math.max(a.Position.Z, b.Position.Z)
	return { minX = ax - half, maxX = bx + half, minZ = az - half, maxZ = bz + half }
end

-- Sea creatures stay in the water (brother A 2026-12-10: "no random monsters get on base"): a spot over the raft's
-- floors is moved straight out from the raft's middle until it is past the edge (plus margin). Y is kept.
function Light.OffFloors(raft: Model, at: Vector3, margin: number): Vector3
	local floors = {}
	local mid = Vector3.zero
	for _, c in raft:GetChildren() do
		if c:IsA("BasePart") and c:GetAttribute("GridX") ~= nil then
			table.insert(floors, c)
			mid += c.Position
		end
	end
	if #floors == 0 then
		return at
	end
	mid /= #floors
	local out = Vector3.new(at.X - mid.X, 0, at.Z - mid.Z)
	out = if out.Magnitude > 1e-3 then out.Unit else Vector3.new(1, 0, 0)
	local p = at
	for _ = 1, 24 do
		local on = false
		for _, c in floors do
			if math.abs(p.X - c.Position.X) < c.Size.X / 2 + margin and math.abs(p.Z - c.Position.Z) < c.Size.Z / 2 + margin then
				on = true
				break
			end
		end
		if not on then
			return p
		end
		p += out * 2
	end
	return p
end

-- Fire lights by day (boss 2026-12-12: "everything near the player glows hot white in daytime"). The raft campfire and
-- the helper camps' torches burn bright enough to light the deck at night, but the same lights in the noon sun bleach
-- everything near them (iguanas, dogs, crates, people) to white. A light tagged "DayDim" with attribute
-- "FullBrightness" is set by LightService to FullBrightness * Light.DayDim(): Config.DAY_DIM.Day by day, full at night,
-- eased at dusk and dawn with the lanterns (LOOK_LANTERN_ON / OFF).
local CollectionService = game:GetService("CollectionService")
local Lighting = game:GetService("Lighting")

-- 0 by day, 1 at night, eased in between (the lanterns' ramp).
function Light.Night(clock: number?): number
	local t = (clock or Lighting.ClockTime) % 24
	local on, off = Config.LOOK_LANTERN_ON, Config.LOOK_LANTERN_OFF
	if t >= on[2] or t < off[1] then
		return 1
	elseif t >= on[1] and t < on[2] then
		return (t - on[1]) / (on[2] - on[1])
	elseif t >= off[1] and t < off[2] then
		return 1 - (t - off[1]) / (off[2] - off[1])
	end
	return 0
end

-- How strong a fire light is now (Config.DAY_DIM.Day at noon .. 1 at night).
function Light.DayDim(clock: number?): number
	local day = Config.DAY_DIM.Day
	return day + (1 - day) * Light.Night(clock)
end

-- Marks a fire light to be dimmed by day; full = its night brightness. Sets it right away.
function Light.SetFull(light: Light, full: number)
	light:SetAttribute("FullBrightness", full)
	if not CollectionService:HasTag(light, "DayDim") then
		CollectionService:AddTag(light, "DayDim")
	end
	light.Brightness = full * Light.DayDim()
end

return Light
