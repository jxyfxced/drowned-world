--!strict
-- The water goes down each Act (ideas.md #14), client side (display only). Draws a sea surface at deck height and a
-- drowned city on both sides of the raft lane, all local to this player (workspace.SeaView). When the server raises
-- this player's Player attribute "WaterStage" the city slowly rises out of the water, showing the old waterline
-- stains, so you see the sea going down as you near the Last City. Nothing here collides or can be hit.
-- TODO(brother): real ruin models and Terrain water (docs/art-needed.md).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))

local player = Players.LocalPlayer

local SEA_Y = Config.RAFT_DECK_Y + Config.WATER_SURFACE_OFFSET
local DROP = Config.WATER_DROP_PER_STAGE
local MAX_STAGE = math.max(1, math.ceil(Config.TOTAL_DAYS / Config.ACT_LENGTH_DAYS))
local TILE = 2048 -- largest part size

local CONCRETE: { Color3 } = Config.LOOK_RUIN_PAINT -- faded paint (docs/art-style.md), not grey
local STAIN = Color3.fromRGB(70, 110, 96) -- old waterline (green-teal)
local RUST = Color3.fromRGB(120, 70, 40)

local function part(parent: Instance, name: string, size: Vector3, cf: CFrame, color: Color3, material: Enum.Material): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = material
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = parent
	return p
end

local root = Instance.new("Folder")
root.Name = "SeaView"

-- Only draw fallback flat Sea parts when real Roblox Terrain water is OFF (prevents double water layer underwater!).
if Config.WATER_SHOW_SEA and not Config.LOOK_TERRAIN_WATER then
	for ix = -1, 1 do
		for iz = -1, 1 do
			local tile = part(
				root,
				"Sea",
				Vector3.new(TILE, 1, TILE),
				CFrame.new(
					Config.WATER_SEA_CENTER_X + ix * TILE,
					SEA_Y - 0.5 - (if Config.LOOK_TERRAIN_WATER then Config.LOOK_PART_SEA_DROP else 0),
					iz * TILE
				),
				Config.LOOK_DEEP_COLOR,
				Enum.Material.SmoothPlastic
			)
			-- Under Look.client's terrain water band this is the deep sea colour; outside it, the far sea.
			tile.Transparency = if Config.LOOK_TERRAIN_WATER then 0 else 0.2
			tile.Reflectance = 0.15
		end
	end
end

-- The drowned city: built once, the same for everyone (fixed seed), then moved up as one model.
local city = Instance.new("Model")
city.Name = "DrownedCity"
city.Parent = root

local rng = Random.new(Config.WATER_RUIN_SEED)
local bottom = SEA_Y - Config.WATER_RUIN_DEPTH
for i = 1, Config.WATER_RUIN_COUNT do
	local side = if i % 2 == 0 then 1 else -1
	local x = rng:NextNumber(Config.WATER_RUIN_X_MIN, Config.WATER_RUIN_X_MAX)
	local z = side * rng:NextNumber(Config.WATER_RUIN_NEAR, Config.WATER_RUIN_FAR)
	local w = rng:NextNumber(18, 56)
	local d = rng:NextNumber(18, 56)
	local top = SEA_Y + rng:NextNumber(Config.WATER_RUIN_PEAK_MIN, Config.WATER_RUIN_PEAK_MAX)
	local h = top - bottom
	local tower = Instance.new("Model")
	tower.Name = "Tower" .. i
	tower.Parent = city
	local turn = CFrame.Angles(0, math.rad(rng:NextNumber(-8, 8)), 0)
	local base = CFrame.new(x, 0, z) * turn
	part(
		tower,
		"Body",
		Vector3.new(w, h, d),
		base + Vector3.new(0, bottom + h / 2, 0),
		CONCRETE[rng:NextInteger(1, #CONCRETE)],
		Enum.Material.Concrete
	)
	-- Waterline stains: where the sea stood in each Act. Only the ones already left behind show above the water.
	for stage = 1, MAX_STAGE do
		local y = SEA_Y - (stage - 1) * DROP
		if y < top - 1 then
			local band = part(tower, "Waterline" .. stage, Vector3.new(w + 0.4, 1.4, d + 0.4), base + Vector3.new(0, y, 0), STAIN, Enum.Material.Slate)
			band.Transparency = 0.15
		end
	end
	-- A broken top floor on some, a bent mast on others.
	local roll = rng:NextNumber()
	if roll < 0.35 then
		local bw, bd, bh = w * rng:NextNumber(0.35, 0.7), d * rng:NextNumber(0.35, 0.7), rng:NextNumber(4, 12)
		local off = Vector3.new(rng:NextNumber(-1, 1) * (w - bw) / 2, top + bh / 2, rng:NextNumber(-1, 1) * (d - bd) / 2)
		part(tower, "Broken", Vector3.new(bw, bh, bd), (base + off) * CFrame.Angles(math.rad(rng:NextNumber(-6, 6)), 0, math.rad(rng:NextNumber(-6, 6))), Config.LOOK_RUIN_ROOF, Enum.Material.Concrete)
	elseif roll < 0.6 then
		local mh = rng:NextNumber(10, 26)
		part(tower, "Mast", Vector3.new(0.8, mh, 0.8), (base + Vector3.new(0, top + mh / 2, 0)) * CFrame.Angles(math.rad(rng:NextNumber(-15, 15)), 0, math.rad(rng:NextNumber(-15, 15))), RUST, Enum.Material.CorrodedMetal)
	end
end

local basePivot = city:GetPivot()
root.Parent = workspace

local offset = Instance.new("NumberValue")
offset.Value = 0
local shown = 0 -- stage on screen
local moving: Tween? = nil

offset.Changed:Connect(function(v: number)
	city:PivotTo(basePivot + Vector3.new(0, v, 0))
end)

local function stageNow(): number
	local s = player:GetAttribute("WaterStage")
	if typeof(s) == "number" and s == s then
		return math.clamp(math.floor(s), 1, MAX_STAGE)
	end
	return 1
end

local function apply(snap: boolean)
	local stage = stageNow()
	if stage == shown then
		return
	end
	shown = stage
	local target = (stage - 1) * DROP
	if moving then
		moving:Cancel()
		moving = nil
	end
	if snap then
		offset.Value = target
		return
	end
	local tween = TweenService:Create(
		offset,
		TweenInfo.new(Config.WATER_DROP_SECONDS, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut),
		{ Value = target }
	)
	moving = tween
	tween:Play()
end

-- Until the save has loaded (and a few seconds after), snap to the right height: a loaded Act III save must not
-- rise slowly on join. Later changes (a harbor) rise slowly.
local loadedAt: number? = if player:GetAttribute("DataLoaded") then os.clock() - 10 else nil
local function settling(): boolean
	return loadedAt == nil or os.clock() - (loadedAt :: number) < 5
end
apply(true)
player:GetAttributeChangedSignal("DataLoaded"):Connect(function()
	if player:GetAttribute("DataLoaded") then
		loadedAt = os.clock()
		apply(true)
	end
end)
player:GetAttributeChangedSignal("WaterStage"):Connect(function()
	apply(settling())
end)
