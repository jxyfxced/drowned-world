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
	return list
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

return Light
