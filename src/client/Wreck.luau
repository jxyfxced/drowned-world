--!strict
-- Makes a place in the town view look like a year under the flood (brother A 2026-12-09: "I don't think that would be
-- floating above water and nothing wrecked"). Display only; same for every player (seed = the place's name).
--   * small props (lamps, signs, chairs, railings) are knocked over, lean, or are gone (washed away),
--   * a mud / algae tint on everything near or under the sea line (where the water stood for months),
--   * every plain part fades a little (a year of sun and salt),
--   * junk floats around the place: planks, barrels, tyres, coolers, roof sheets, a fridge.
-- Loot buildings and tagged parts are only tinted, never moved (their server spots must still match).

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))

local Wreck = {}

local function seedOf(name: string): number
	local h = 7
	for i = 1, #name do
		h = (h * 31 + string.byte(name, i)) % 2147483647
	end
	return h
end

local function tint(p: BasePart, surface: number)
	local c = p.Color:Lerp(Config.PLACE_WRECK_FADE_TO, Config.PLACE_WRECK_FADE)
	local line = surface + Config.PLACE_WRECK_MUD_HEIGHT
	local top = p.Position.Y + p.Size.Y / 2
	if top < line then
		c = c:Lerp(Config.PLACE_WRECK_MUD, Config.PLACE_WRECK_MUD_MIX) -- low steps, docks, cars: muddy all over
	elseif p.Position.Y - p.Size.Y / 2 < line then
		c = c:Lerp(Config.PLACE_WRECK_MUD, Config.PLACE_WRECK_MUD_MIX * 0.25) -- walls into the water: a little dirty
	end
	p.Color = c
end

local function protected(p: BasePart, keep: { [Instance]: boolean }): boolean
	if #CollectionService:GetTags(p) > 0 then
		return true
	end
	local a: Instance? = p
	while a do
		if keep[a] then
			return true
		end
		a = a.Parent
	end
	return false
end

-- Knocks a prop over: turns it around the middle of its bottom face, sideways by `deg`.
local function tip(p: BasePart, rng: Random, deg: number)
	local bottom = p.CFrame * CFrame.new(0, -p.Size.Y / 2, 0)
	local yaw = rng:NextNumber(0, math.pi * 2)
	local axis = Vector3.new(math.cos(yaw), 0, math.sin(yaw))
	local turn = CFrame.fromAxisAngle(axis, math.rad(deg))
	local rel = bottom:ToObjectSpace(p.CFrame)
	p.CFrame = CFrame.new(bottom.Position) * turn * (bottom - bottom.Position) * rel
end

type Junk = { kind: string, size: Vector3, color: Color3, material: Enum.Material, shape: Enum.PartType?, sink: number }
local JUNK: { Junk } = {
	{ kind = "Plank", size = Vector3.new(7, 0.5, 1.4), color = Color3.fromRGB(150, 112, 74), material = Enum.Material.WoodPlanks, sink = 0.1 },
	{ kind = "Plank", size = Vector3.new(5, 0.5, 1.2), color = Color3.fromRGB(128, 96, 64), material = Enum.Material.WoodPlanks, sink = 0.1 },
	{ kind = "Barrel", size = Vector3.new(4, 2.6, 2.6), color = Color3.fromRGB(46, 92, 150), material = Enum.Material.Plastic, shape = Enum.PartType.Cylinder, sink = 0.9 },
	{ kind = "Barrel", size = Vector3.new(4, 2.6, 2.6), color = Color3.fromRGB(196, 92, 40), material = Enum.Material.Metal, shape = Enum.PartType.Cylinder, sink = 0.9 },
	{ kind = "Tyre", size = Vector3.new(1, 3, 3), color = Color3.fromRGB(32, 32, 34), material = Enum.Material.Rubber, shape = Enum.PartType.Cylinder, sink = 0.3 },
	{ kind = "Cooler", size = Vector3.new(2.6, 1.6, 1.6), color = Color3.fromRGB(236, 236, 230), material = Enum.Material.Plastic, sink = 0.7 },
	{ kind = "RoofSheet", size = Vector3.new(8, 0.3, 5), color = Color3.fromRGB(140, 146, 150), material = Enum.Material.CorrodedMetal, sink = 0.05 },
	{ kind = "Fridge", size = Vector3.new(3, 5.5, 2.6), color = Color3.fromRGB(222, 218, 206), material = Enum.Material.SmoothPlastic, sink = 2.2 },
	{ kind = "Pallet", size = Vector3.new(4, 0.6, 4), color = Color3.fromRGB(176, 142, 96), material = Enum.Material.Wood, sink = 0.15 },
	{ kind = "Door", size = Vector3.new(3.6, 0.4, 7), color = Color3.fromRGB(110, 140, 120), material = Enum.Material.Wood, sink = 0.1 },
}

local bobbing: { { part: BasePart, base: CFrame, phase: number } } = {}

-- Wrecks one place in the view. `keep` = loot buildings (only tinted). Returns the junk folder.
function Wreck.Apply(place: Model, name: string, centre: Vector3, radius: number, surface: number, keep: { [Instance]: boolean })
	local rng = Random.new(seedOf(name))
	for _, d in place:GetDescendants() do
		if not d:IsA("BasePart") or d.Transparency >= 1 then
			continue
		end
		tint(d, surface)
		if protected(d, keep) or math.max(d.Size.X, d.Size.Y, d.Size.Z) >= Config.PLACE_WRECK_SMALL then
			continue
		end
		local roll = rng:NextNumber()
		if roll < Config.PLACE_WRECK_GONE then
			d.Transparency = 1
			d.CanCollide = false
		elseif roll < Config.PLACE_WRECK_GONE + Config.PLACE_WRECK_FALLEN then
			tip(d, rng, rng:NextNumber(55, 88))
		elseif roll < Config.PLACE_WRECK_GONE + Config.PLACE_WRECK_FALLEN + Config.PLACE_WRECK_LEAN then
			tip(d, rng, rng:NextNumber(6, 18))
		end
	end

	local junk = Instance.new("Folder")
	junk.Name = "Junk"
	for i = 1, Config.PLACE_DEBRIS_COUNT do
		local j = JUNK[rng:NextInteger(1, #JUNK)]
		local angle = rng:NextNumber(0, math.pi * 2)
		local r = math.max(30, radius) * rng:NextNumber(0.55, 1.15)
		local at = centre + Vector3.new(math.cos(angle) * r, 0, math.sin(angle) * r)
		local p = Instance.new("Part")
		p.Name = j.kind
		p.Anchored = true
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		p.CastShadow = false
		p.Size = j.size
		p.Color = j.color:Lerp(Config.PLACE_WRECK_FADE_TO, Config.PLACE_WRECK_FADE)
		p.Material = j.material
		if j.shape then
			p.Shape = j.shape
		end
		local tilt = CFrame.Angles(math.rad(rng:NextNumber(-12, 12)), rng:NextNumber(0, math.pi * 2), math.rad(rng:NextNumber(-12, 12)))
		local y = surface + j.size.Y / 2 - j.sink - (if j.kind == "Tyre" then 1.3 else 0)
		local base = CFrame.new(at.X, y, at.Z) * tilt
		if j.kind == "Tyre" then
			base = CFrame.new(at.X, y, at.Z) * CFrame.Angles(0, 0, math.rad(90 + rng:NextNumber(-10, 10)))
		end
		p.CFrame = base
		p.Parent = junk
		table.insert(bobbing, { part = p, base = base, phase = rng:NextNumber(0, math.pi * 2) })
	end
	junk.Parent = place
	return junk
end

-- Forget junk that is gone (the view was rebuilt).
function Wreck.Prune()
	for i = #bobbing, 1, -1 do
		if not bobbing[i].part.Parent then
			table.remove(bobbing, i)
		end
	end
end

local frame = 0
RunService.RenderStepped:Connect(function()
	frame += 1
	if frame % 2 == 1 or #bobbing == 0 then
		return
	end
	local cam = workspace.CurrentCamera
	local camPos = if cam then cam.CFrame.Position else Vector3.zero
	local t = os.clock()
	local range = Config.PLACE_DEBRIS_RANGE
	for _, b in bobbing do
		local pos = b.base.Position
		if (pos - camPos).Magnitude < range then
			local s = math.sin(t * 0.9 + b.phase)
			b.part.CFrame = b.base * CFrame.new(0, s * Config.PLACE_DEBRIS_BOB, 0) * CFrame.Angles(s * 0.04, 0, math.cos(t * 0.7 + b.phase) * 0.04)
		end
	end
end)

return Wreck
