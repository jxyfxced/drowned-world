--!strict
-- BiomeWorld: Shared terrain sculpting + custom architectural map & seabed topography builder.
-- Replaces flat rectangular plates & boxy wall cages with full organic Terrain islands, coves,
-- multi-level ruins, coastal docks, glacier peaks, coral reefs, and underwater canyons down to Y = -46.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Terrain = workspace.Terrain
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Places = require(Shared:WaitForChild("Places"))
local LairDecor = require(script.Parent:WaitForChild("LairDecor"))

local BiomeWorld = {}

local function seabedFloorY(seaY: number): number
	return seaY - (Config.LOOK_WATER_DEPTH or 40)
end

local function seabedAnchorY(seaY: number): number
	return seaY - math.max((Config.LOOK_WATER_DEPTH or 40) + 6, 46)
end

local terrainRayParams: RaycastParams? = nil
local function getTerrainRayParams(): RaycastParams
	if not terrainRayParams then
		local rp = RaycastParams.new()
		rp.FilterType = Enum.RaycastFilterType.Include
		rp.FilterDescendantsInstances = { Terrain }
		rp.IgnoreWater = true
		terrainRayParams = rp
	end
	return terrainRayParams :: RaycastParams
end

local function terrainTopAt(x: number, z: number, fallbackY: number, seaY: number): number
	local hit = workspace:Raycast(Vector3.new(x, seaY + 45, z), Vector3.new(0, -120, 0), getTerrainRayParams())
	if hit and hit.Material ~= Enum.Material.Water and hit.Position.Y <= seaY + 40 then
		return hit.Position.Y
	end
	return fallbackY
end

-- Strict deep-water Terrain check: returns seabed height ONLY when Terrain is >= minDepth studs below seaY
-- (and returns fallbackY only when SeaService hasn't built terrain at that outer XZ yet).
local function underwaterFloorAt(x: number, z: number, seaY: number, minDepth: number): number?
	local hit = workspace:Raycast(Vector3.new(x, seaY + 45, z), Vector3.new(0, -135, 0), getTerrainRayParams())
	if hit and hit.Material ~= Enum.Material.Water then
		if hit.Position.Y > seaY - minDepth then
			return nil
		end
		return hit.Position.Y
	end
	local fb = seabedFloorY(seaY)
	if fb > seaY - minDepth then
		return nil
	end
	return fb
end

local function isClearDeepWater(cx: number, cz: number, pad: number, seaY: number, minDepth: number): boolean
	if not underwaterFloorAt(cx, cz, seaY, minDepth) then
		return false
	end
	for _, off in { { pad, 0 }, { -pad, 0 }, { 0, pad }, { 0, -pad } } do
		if not underwaterFloorAt(cx + off[1], cz + off[2], seaY, minDepth) then
			return false
		end
	end
	return true
end

local function mkPart(
	parent: Instance,
	name: string,
	size: Vector3,
	cf: CFrame,
	color: Color3,
	mat: Enum.Material?,
	collide: boolean?
): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = mat or Enum.Material.SmoothPlastic
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Anchored = true
	p.CanCollide = collide ~= false
	p.CanQuery = collide ~= false
	p.CanTouch = false
	p.CastShadow = (collide ~= false) and size.Magnitude > 6
	p.Parent = parent
	return p
end

local function mkWedge(
	parent: Instance,
	name: string,
	size: Vector3,
	cf: CFrame,
	color: Color3,
	mat: Enum.Material?,
	collide: boolean?
): WedgePart
	local w = Instance.new("WedgePart")
	w.Name = name
	w.Size = size
	w.CFrame = cf
	w.Color = color
	w.Material = mat or Enum.Material.SmoothPlastic
	w.TopSurface = Enum.SurfaceType.Smooth
	w.BottomSurface = Enum.SurfaceType.Smooth
	w.Anchored = true
	w.CanCollide = collide ~= false
	w.CanQuery = collide ~= false
	w.CanTouch = false
	w.Parent = parent
	return w
end

local function placeRSAsset(parent: Instance, name: string, cf: CFrame, scale: number, collide: boolean?): boolean
	local assets = ReplicatedStorage:FindFirstChild("Assets")
	local tpl = assets and assets:FindFirstChild(name)
	if not tpl or not tpl:IsA("Model") then
		return false
	end
	local cl = tpl:Clone()
	local solid = collide ~= false
	if name == "StormCoastalPalm" or name == "CoastalPalm" then
		cl.PrimaryPart = nil
		local minX, maxX, minY, minZ, maxZ = math.huge, -math.huge, math.huge, math.huge, -math.huge
		for _, d in cl:GetDescendants() do
			if d:IsA("BasePart") then
				local hs = d.Size * 0.5
				local pcf = d.CFrame
				for _, sx in { -1, 1 } do
					for _, sy in { -1, 1 } do
						for _, sz in { -1, 1 } do
							local wp = pcf:PointToWorldSpace(Vector3.new(sx * hs.X, sy * hs.Y, sz * hs.Z))
							if wp.X < minX then minX = wp.X end
							if wp.X > maxX then maxX = wp.X end
							if wp.Y < minY then minY = wp.Y end
							if wp.Z < minZ then minZ = wp.Z end
							if wp.Z > maxZ then maxZ = wp.Z end
						end
					end
				end
			end
		end
		if minX < maxX then
			cl.WorldPivot = CFrame.new((minX + maxX) * 0.5, minY, (minZ + maxZ) * 0.5)
		end
	end
	for _, d in cl:GetDescendants() do
		if d:IsA("LuaSourceContainer") then
			d:Destroy()
		elseif d:IsA("BasePart") then
			d.Anchored = true
			d.CanCollide = solid
			d.CanQuery = solid
			d.CanTouch = false
			if not solid then
				d.CastShadow = false
			end
		end
	end
	cl:ScaleTo(scale)
	cl:PivotTo(cf)
	cl.Parent = parent
	return true
end

-- Sculpts a true multi-octave noise Terrain island (`WriteVoxels` at 4-stud res): flat harbor/arena zone,
-- open boat entry cove along -Z, smooth terraced beaches, gentle back/flank hills, underwater reef slopes to Y=-46,
-- and immediate surrounding Water so every boss island looks natural and organic!
function BiomeWorld.SculptIsland(
	centre: CFrame,
	innerHalf: Vector2,
	seaY: number,
	floorTopY: number,
	matTop: Enum.Material,
	matSub: Enum.Material,
	_ridgeCount: number?,
	ridgeHeight: number?,
	seed: number?
)
	local sSeed = (seed or 404) * 0.137
	local seabedY = seaY - 46
	local cx, cz = centre.Position.X, centre.Position.Z
	local baseR = math.max(innerHalf.X, innerHalf.Y)
	local outerR = baseR + 68
	local maxHillH = math.min(ridgeHeight or 14, 18)

	local minV = Vector3.new(cx - outerR, seabedY - 6, cz - outerR)
	local maxV = Vector3.new(cx + outerR, floorTopY + maxHillH + 6, cz + outerR)
	local rgn = Region3.new(minV, maxV):ExpandToGrid(4)
	local mats, occs = Terrain:ReadVoxels(rgn, 4)
	local gSize = mats.Size
	local org = rgn.CFrame.Position - rgn.Size * 0.5

	for ix = 1, gSize.X do
		local wx = org.X + (ix - 0.5) * 4
		for iz = 1, gSize.Z do
			local wz = org.Z + (iz - 0.5) * 4
			local loc = centre:PointToObjectSpace(Vector3.new(wx, floorTopY, wz))
			local n1 = math.noise(wx * 0.022, wz * 0.022, sSeed)
			local n2 = math.noise(wx * 0.055, wz * 0.055, sSeed + 7.1) * 0.4
			local ang = math.atan2(loc.Z, loc.X)
			local warp = 1.0 + 0.22 * math.sin(ang * 3 + sSeed) + 0.14 * n1

			-- Normalized rectangular/elliptical distance around combat deck + cove opening at -Z
			local rx = math.abs(loc.X) / math.max(12, innerHalf.X * warp)
			local rz = math.abs(loc.Z) / math.max(12, innerHalf.Y * warp)
			local dBox = math.max(rx, rz)
			local dRadial = Vector2.new(loc.X / (innerHalf.X + 26), loc.Z / (innerHalf.Y + 26)).Magnitude

			-- Open boat channel at front (-Z) so piers, ramps & docks stay clear above water
			local isFrontChannel = loc.Z < -innerHalf.Y * 0.55 and math.abs(loc.X) < innerHalf.X * 0.72

			local surfH: number
			if rx <= 0.96 and rz <= 0.96 then
				-- Strictly below combat floor platter (solid ground under deck, zero protrusions!)
				surfH = floorTopY - 2.2
			elseif rx <= 1.18 and loc.Z > innerHalf.Y * 0.85 and loc.Z <= innerHalf.Y * 1.45 then
				-- Flat coastal build pad behind deck so buildings never get sand dunes clipping through doorways!
				surfH = floorTopY - 0.55
			elseif isFrontChannel then
				local drop = math.clamp((-loc.Z - innerHalf.Y * 0.55) / 28, 0, 1)
				surfH = (floorTopY - 2.4) * (1 - drop) + (seabedY + 2) * drop
			elseif dRadial < 1.15 then
				-- Gentle perimeter shoreline + subtle low scenic hills on far flanks/back ridge
				local edgeT = math.clamp((dBox - 0.96) / 0.55, 0, 1)
				local backBias = math.clamp((loc.Z - innerHalf.Y * 0.9) / (innerHalf.Y * 1.1), 0, 1)
				local hill = math.max(0, (n1 + n2 + 0.25)) * maxHillH * backBias * math.sin(edgeT * math.pi)
				surfH = math.min((floorTopY - 1.2) + hill - edgeT * 3.0, floorTopY + maxHillH)
			else
				-- Smooth continental shelf descending organically down to ocean floor (-46)
				local slopeT = math.clamp((dRadial - 1.15) / 0.85, 0, 1)
				local undul = (n1 * 5.0 + n2 * 3.0) * (1 - slopeT * 0.5)
				surfH = (floorTopY - 5.4) * (1 - slopeT) + seabedY * slopeT + undul
			end

			for iy = 1, gSize.Y do
				local wy = org.Y + (iy - 0.5) * 4
				local voxOcc = occs[ix][iy][iz]
				local voxMat = mats[ix][iy][iz]
				if wy <= surfH + 1.5 then
					local occ = math.clamp((surfH + 2.0 - wy) / 4.0, 0.25, 1.0)
					if occ >= voxOcc or voxMat == Enum.Material.Water or voxMat == Enum.Material.Air then
						occs[ix][iy][iz] = occ
						if wy <= seabedY + 3.0 then
							mats[ix][iy][iz] = Enum.Material.Sand
						elseif wy >= surfH - 3.5 and wy >= seaY - 1.0 then
							mats[ix][iy][iz] = matTop
						else
							mats[ix][iy][iz] = matSub
						end
					end
				elseif wy <= seaY then
					if voxMat == Enum.Material.Air then
						mats[ix][iy][iz] = Enum.Material.Water
						occs[ix][iy][iz] = 1.0
					end
				end
			end
		end
	end
	Terrain:WriteVoxels(rgn, 4, mats, occs)
	task.wait()
end

-- Natural underwater reefs, sunken ship/highway wreckage, branching coral & tall swaying kelp around ANY island.
function BiomeWorld.PopulateSeabed(
	parent: Instance,
	centre: CFrame,
	radius: number,
	seaY: number,
	seed: number?
)
	local rng = Random.new(seed or 909)
	local fallbackY = seabedFloorY(seaY)
	local anchorY = seabedAnchorY(seaY)
	local m = Instance.new("Model")
	m.Name = "UnderwaterTopography"

	for i = 1, 60 do
		local a = (i / 60) * math.pi * 2 + rng:NextNumber(-0.18, 0.18)
		local d = radius + rng:NextNumber(24, 160)
		local px, pz, surfY: number? = 0, 0, nil
		for tryPush = 0, 3 do
			local td = d + tryPush * 45
			local tx = centre.Position.X + math.cos(a) * td
			local tz = centre.Position.Z + math.sin(a) * td
			local sy = underwaterFloorAt(tx, tz, seaY, 16)
			if sy then
				px, pz, surfY = tx, tz, sy
				break
			end
		end
		if not surfY then
			continue
		end
		local pos = Vector3.new(px, surfY, pz)
		if i % 2 == 0 then
			Terrain:FillBall(pos + Vector3.new(0, -2.5, 0), rng:NextNumber(7, 11), if i % 4 == 0 then Enum.Material.Rock else Enum.Material.Slate)
		end

		-- Towering Golden Giant Kelp cluster clamped strictly below seaY - 3 so fronds never breach air!
		local headroom = (seaY - 3.5) - surfY
		if headroom >= 14 then
			local kScale = math.clamp(headroom / 23.0, 0.55, 1.35)
			if not placeRSAsset(m, "UnderwaterGoldenKelp", CFrame.new(pos - Vector3.new(0, 0.4, 0)) * CFrame.Angles(0, rng:NextNumber(0, 6.28), 0), rng:NextNumber(0.65 * kScale, kScale), false) then
				for k = 1, 4 do
					local kh = math.min(rng:NextNumber(14, 24), headroom - 1)
					local kx = pos.X + rng:NextNumber(-4, 4)
					local kz = pos.Z + rng:NextNumber(-4, 4)
					local stalk = mkPart(
						m,
						"GoldenKelp",
						Vector3.new(1.5, kh, 0.3),
						CFrame.new(kx, surfY + kh * 0.45, kz) * CFrame.Angles(rng:NextNumber(-0.14, 0.14), rng:NextNumber(0, 6.28), rng:NextNumber(-0.14, 0.14)),
						if k % 2 == 0 then Color3.fromRGB(204, 158, 42) else Color3.fromRGB(168, 134, 34),
						Enum.Material.Grass,
						false
					)
					mkPart(m, "KelpBlade", Vector3.new(2.2, 0.18, 1.0), stalk.CFrame * CFrame.new(1.0, kh * 0.25, 0) * CFrame.Angles(0.2, 0.3, -0.3), Color3.fromRGB(218, 174, 48), Enum.Material.Grass, false)
				end
			end
		end

		-- Vibrant Brain Coral + Pink Staghorn + Magenta-Teal Shelf Coral Gardens (only where coral maxY <= seaY - 3)
		if i % 2 == 1 and surfY <= seaY - 12 then
			local cScale = math.clamp(((seaY - 3.5) - surfY) / 5.0, 0.85, 1.45)
			if not placeRSAsset(m, "UnderwaterCoralCluster", CFrame.new(pos - Vector3.new(0, 0.3, 0)) * CFrame.Angles(0, rng:NextNumber(0, 6.28), 0), rng:NextNumber(0.95, cScale), false) then
				local brain = mkPart(m, "BrainCoral", Vector3.new(4.2, 2.8, 4.0), CFrame.new(pos + Vector3.new(-1.2, 1.1, 0)), Color3.fromRGB(58, 176, 156), Enum.Material.Pebble, false)
				brain.Shape = Enum.PartType.Ball
				local stagCol = if i % 3 == 0 then Color3.fromRGB(242, 108, 102) else Color3.fromRGB(224, 82, 156)
				for b = 1, 3 do
					mkPart(
						m,
						"CoralBranch",
						Vector3.new(1.3, rng:NextNumber(3.0, 5.5), 1.2),
						CFrame.new(pos.X + b * 1.4 - 2.0, surfY + 2.2, pos.Z + (b % 2)) * CFrame.Angles(rng:NextNumber(-0.4, 0.4), b * 1.1, rng:NextNumber(-0.4, 0.4)),
						stagCol,
						Enum.Material.SmoothPlastic,
						false
					)
				end
			end
		end
	end

	-- Sunken city/highway PBR ruins anchored strictly in deep seabed water (Y <= -42)
	local sigX, sigZ = centre.Position.X - radius * 0.7, centre.Position.Z - radius - 42
	local sigY = underwaterFloorAt(sigX, sigZ, seaY, 22)
	if sigY then
		local sigFootH = math.max(4, sigY - anchorY + 2)
		mkPart(m, "ReefPropFooting", Vector3.new(10, sigFootH, 10), CFrame.new(sigX, sigY - sigFootH * 0.5 + 0.4, sigZ), Color3.fromRGB(72, 78, 74), Enum.Material.Rock, true)
		placeRSAsset(m, "SubmergedTrafficSignalCluster", CFrame.new(sigX, sigY, sigZ) * CFrame.Angles(0, 0.4, 0.08), 1.45, true)
	end

	local clutX, clutZ = centre.Position.X + radius * 0.75, centre.Position.Z + radius + 38
	local clutY = underwaterFloorAt(clutX, clutZ, seaY, 16)
	if clutY then
		local clutFootH = math.max(4, clutY - anchorY + 2)
		mkPart(m, "ReefClutterFooting", Vector3.new(11, clutFootH, 11), CFrame.new(clutX, clutY - clutFootH * 0.5 + 0.4, clutZ), Color3.fromRGB(72, 78, 74), Enum.Material.Rock, true)
		placeRSAsset(m, "RustedMarineClutter", CFrame.new(clutX, clutY, clutZ) * CFrame.Angles(0, -0.7, 0.06), 1.4, true)
	end

	m.Parent = parent
end

-- Conical layered organic evergreen frost pine (zero boxy squares!) or cloned Blender BiomeFrostPine
function BiomeWorld.BuildFrostPine(parent: Instance, pos: Vector3, scale: number, seed: number, decorated: boolean?)
	if placeRSAsset(parent, "BiomeFrostPine", CFrame.new(pos) * CFrame.Angles(0, seed * 1.3, 0), scale * 1.25, true) then
		return
	end
	local pm = Instance.new("Model")
	pm.Name = "FrostPine"
	local trunk = mkPart(pm, "PineTrunk", Vector3.new(13 * scale, 2.4 * scale, 2.4 * scale), CFrame.new(pos + Vector3.new(0, 6.5 * scale, 0)) * CFrame.Angles(0, 0, math.pi * 0.5), Color3.fromRGB(90, 58, 38), Enum.Material.Wood, true)
	trunk.Shape = Enum.PartType.Cylinder

	local bulbs = { Color3.fromRGB(255, 65, 65), Color3.fromRGB(255, 215, 60), Color3.fromRGB(70, 235, 130), Color3.fromRGB(80, 200, 255) }
	for t = 1, 5 do
		local rad = (7.2 - t * 1.15) * scale
		local py = (4.2 + t * 2.9) * scale
		local segs = 7
		for s = 1, segs do
			local ang = (s / segs) * math.pi * 2 + t * 0.45 + seed
			local w = mkWedge(pm, "NeedleFrond", Vector3.new(rad * 0.78, 3.2 * scale, rad), CFrame.new(pos + Vector3.new(0, py, 0)) * CFrame.Angles(0, ang, 0) * CFrame.new(0, 0, rad * 0.34), Color3.fromRGB(24, 96, 48), Enum.Material.Grass, true)
			mkWedge(pm, "SnowFrond", Vector3.new(rad * 0.72, 1.3 * scale, rad * 0.92), w.CFrame * CFrame.new(0, 1.05 * scale, 0), Color3.fromRGB(238, 246, 255), Enum.Material.Snow, false)
			if decorated and (s + t) % 2 == 0 then
				local b = mkPart(pm, "TreeLightBulb", Vector3.new(0.75 * scale, 0.75 * scale, 0.75 * scale), w.CFrame * CFrame.new(0, -0.5 * scale, rad * 0.45), bulbs[(s + t) % #bulbs + 1], Enum.Material.Neon, false)
				b.Shape = Enum.PartType.Ball
			end
		end
	end
	pm.Parent = parent
end

-- Sharp tapered hexagonal glacier crystal peaks rooted into rock terrain (never flat boxes!)
function BiomeWorld.BuildGlacierPeak(parent: Instance, pos: Vector3, height: number, width: number, rot: number)
	if placeRSAsset(parent, "BiomeGlacierMassif", CFrame.new(pos + Vector3.new(0, -6, 0)) * CFrame.Angles(0, rot, 0), height / 34, true) then
		return
	end
	local gm = Instance.new("Model")
	gm.Name = "GlacierPeak"
	-- Anchor deep into terrain underneath with dark basalt rock core
	Terrain:FillBall(pos + Vector3.new(0, 3, 0), width * 0.9, Enum.Material.Rock)
	Terrain:FillBall(pos + Vector3.new(0, height * 0.32, 0), width * 0.75, Enum.Material.Glacier)
	-- Tapered crystalline ice spire cluster (wedges flipped outward cleanly to form real sharp glacier peaks!)
	for s = 1, 6 do
		local a = (s / 6) * math.pi * 2 + rot
		local tilt = CFrame.Angles(math.rad(10), 0, 0)
		local w = mkWedge(
			gm,
			"IceCrystalFace",
			Vector3.new(width * 0.72, height, width * 0.62),
			CFrame.new(pos + Vector3.new(0, height * 0.42, 0)) * CFrame.Angles(0, a + math.pi, 0) * CFrame.new(0, 0, width * 0.22) * tilt,
			if s % 2 == 0 then Color3.fromRGB(110, 206, 252) else Color3.fromRGB(82, 182, 236),
			Enum.Material.Ice,
			true
		)
		w.Transparency = 0.14
	end
	gm.Parent = parent
end

-- Helper: small timber/shingled gable cabin or shack with warm windows & roof (custom per biome theme)
local function buildGableBuilding(
	parent: Instance,
	cf: CFrame,
	w: number,
	d: number,
	wallH: number,
	wallCol: Color3,
	wallMat: Enum.Material,
	roofCol: Color3,
	winCol: Color3,
	snowRoof: boolean?,
	anchorBottomY: number?
)
	local m = Instance.new("Model")
	m.Name = "CoastalStructure"
	local t = 1.2
	local bottomY = anchorBottomY or -46
	local baseH = math.max(3, (cf.Position.Y + 0.2) - (bottomY - 1))
	mkPart(m, "Base", Vector3.new(w + 2, baseH, d + 2), cf * CFrame.new(0, 0.2 - baseH * 0.5, 0), Color3.fromRGB(78, 82, 86), Enum.Material.Concrete, true)
	mkPart(m, "WallB", Vector3.new(w, wallH, t), cf * CFrame.new(0, wallH * 0.5, d * 0.5 - t * 0.5), wallCol, wallMat, true)
	mkPart(m, "WallF", Vector3.new(w, wallH, t), cf * CFrame.new(0, wallH * 0.5, -d * 0.5 + t * 0.5), wallCol, wallMat, true)
	mkPart(m, "WallL", Vector3.new(t, wallH, d), cf * CFrame.new(-w * 0.5 + t * 0.5, wallH * 0.5, 0), wallCol, wallMat, true)
	mkPart(m, "WallR", Vector3.new(t, wallH, d), cf * CFrame.new(w * 0.5 - t * 0.5, wallH * 0.5, 0), wallCol, wallMat, true)
	-- Peaked Λ gable roof wedges (sloping cleanly DOWNWARD outward from center ridge!)
	local pitchH = math.max(4, w * 0.26)
	for _, s in { -1, 1 } do
		local g = mkWedge(
			m,
			"RoofSlope",
			Vector3.new(d + 2.6, pitchH, w * 0.5 + 1.4),
			cf * CFrame.new(s * (w * 0.25 + 0.35), wallH + pitchH * 0.5, 0) * CFrame.Angles(0, -s * math.pi * 0.5, 0),
			roofCol,
			Enum.Material.WoodPlanks,
			true
		)
		if snowRoof then
			mkWedge(
				m,
				"SnowRoof",
				Vector3.new(d + 2.8, 1.3, w * 0.5 + 1.6),
				g.CFrame * CFrame.new(0, 0.9, 0),
				Color3.fromRGB(238, 246, 255),
				Enum.Material.Snow,
				false
			)
		end
	end
	-- Warm glowing windows along front facade
	for _, wx in { -w * 0.28, w * 0.28 } do
		local win = mkPart(m, "WarmWindow", Vector3.new(3.4, 3.2, 0.3), cf * CFrame.new(wx, wallH * 0.55, -d * 0.5 - 0.1), winCol, Enum.Material.Neon, false)
		local pl = Instance.new("PointLight")
		pl.Range = 28
		pl.Brightness = 1.4
		pl.Color = winCol
		pl.Parent = win
	end
	m.Parent = parent
end

-- Replaces old flat FrostbiteCove disc & square-box pines with a full Arctic peninsula mountain & harbor map!
-- Shared monumental sculpted Terrain cave/grotto cavern (organic rock/ice mountain dome hollowed with Terrain Air, zero boxy slabs).
local function buildBossCaveCavern(parent: Instance, id: string, centre: CFrame, half: Vector2, seaY: number, isIce: boolean?)
	local cav = Instance.new("Model")
	cav.Name = "BossCaveCavern_" .. id
	local hx, hz = half.X, half.Y
	local wallMat = if isIce then Enum.Material.Ice else if id == "Cartzilla" or id == "BigRed" then Enum.Material.Slate else Enum.Material.Rock
	local subMat = if isIce then Enum.Material.Glacier else Enum.Material.Basalt
	local crystalCol = if isIce then Color3.fromRGB(120, 228, 255)
		elseif id == "PuttPutt" or id == "Cartzilla" then Color3.fromRGB(255, 198, 92)
		elseif id == "BigRed" then Color3.fromRGB(255, 118, 64)
		else Color3.fromRGB(96, 236, 212)
	local roofH = math.clamp(math.min(hx, hz) * 0.62, 34, 48)
	local floorTopY = centre.Position.Y

	-- 1. Sculpt natural craggy mountain/glacier dome using continuous overlapping Terrain spheres (leaving wide -Z cave bay open!)
	local nRing = 18
	for i = 0, nRing - 1 do
		local t = i / (nRing - 1)
		local ang = math.rad(-28 + t * 236)
		local rScale = 0.96 + ((i % 3) * 0.04)
		local wx = math.cos(ang) * (hx * rScale)
		local wz = math.sin(ang) * (hz * rScale)
		local baseR = 21 + (i % 3) * 3
		Terrain:FillBall((centre * CFrame.new(wx * 1.05, -14, wz * 1.05)).Position, baseR + 8, subMat)
		Terrain:FillBall((centre * CFrame.new(wx, 6, wz)).Position, baseR + 3, if i % 2 == 0 then wallMat else subMat)
		Terrain:FillBall((centre * CFrame.new(wx * 0.72, roofH * 0.72, wz * 0.72)).Position, baseR * 0.96, wallMat)
	end
	-- Continuous rock/ice peak dome cap overhead anchored firmly into the ring walls (no detached floating chunks)
	Terrain:FillBall((centre * CFrame.new(0, roofH + 2, hz * 0.14)).Position, math.max(hx, hz) * 0.72, wallMat)
	for _, ox in { -hx * 0.34, 0, hx * 0.34 } do
		Terrain:FillBall((centre * CFrame.new(ox, roofH, -hz * 0.06)).Position, 26, subMat)
	end

	-- 2. Carve spacious vaulted interior + wide unobstructed Cave Mouth tunnel at -Z (capped safely below solid dome ceiling!)
	local carveR = math.min(hx, hz) * 0.78
	Terrain:FillCylinder(centre * CFrame.new(0, roofH * 0.43, hz * 0.05), roofH * 0.86, carveR, Enum.Material.Air)
	-- Deeply carve wide, unmistakable arched Cave Mouth straight from interior out past the mountain wall (-Z)
	for tz = 0, 8 do
		local zPos = -hz * (0.24 + tz * 0.14)
		Terrain:FillBall((centre * CFrame.new(0, 15, zPos)).Position, 29, Enum.Material.Air)
		Terrain:FillBall((centre * CFrame.new(-16, 13, zPos)).Position, 21, Enum.Material.Air)
		Terrain:FillBall((centre * CFrame.new(16, 13, zPos)).Position, 21, Enum.Material.Air)
	end
	-- Keep floor approach flat & clear above deck so players see straight into the lit cavern
	Terrain:FillCylinder(centre * CFrame.new(0, 12, -hz * 0.82), 22, math.clamp(hx * 0.24, 24, 34), Enum.Material.Air)

	-- 3. Tapered pointed crystal clusters, ceiling-anchored stalactite clusters & mossy/coral/rocky floor clusters
	local function addCrystalCluster(at: CFrame, s: number, lightOn: boolean)
		for si = 1, 3 do
			local shard = mkWedge(cav, "CaveCrystal", Vector3.new(1.4 * s, (4.5 + si * 1.4) * s, 1.4 * s), at * CFrame.new((si - 2) * 1.1 * s, 2.2 * s, 0) * CFrame.Angles(0.18 * (si - 2), si * 1.1, 0.22 * (si - 2)), crystalCol, Enum.Material.Neon, false)
			if lightOn and si == 2 then
				local pl = Instance.new("PointLight")
				pl.Color = crystalCol
				pl.Range = 54
				pl.Brightness = 2.0
				pl.Shadows = false
				pl.Parent = shard
			end
		end
	end

	local function addStalactiteCluster(at: CFrame, s: number, seed: number)
		-- Only hang stalactites directly embedded into a verified solid Terrain ceiling (never floating in open sky!)
		local wp = at.Position
		local upHit = workspace:Raycast(Vector3.new(wp.X, floorTopY + 6, wp.Z), Vector3.new(0, 75, 0), getTerrainRayParams())
		if not upHit or upHit.Material == Enum.Material.Water or upHit.Position.Y < floorTopY + 18 then
			return
		end
		local solidAbove = workspace:Raycast(upHit.Position + Vector3.new(0, 8, 0), Vector3.new(0, -10, 0), getTerrainRayParams())
		if not solidAbove then
			return
		end
		local attachCF = CFrame.new(wp.X, upHit.Position.Y + 0.8, wp.Z)
		local capCol = if isIce then Color3.fromRGB(142, 206, 232) else Color3.fromRGB(68, 74, 70)
		local cap = mkPart(cav, "StalactiteCap", Vector3.new(6.8 * s, 3.4 * s, 6.8 * s), attachCF, capCol, wallMat, false)
		cap.Shape = Enum.PartType.Ball
		for si = 1, 4 do
			local a = (si / 4) * math.pi * 2 + seed * 0.7
			local rad = (0.8 + (si % 2) * 0.8) * s
			local len = (6.5 + ((si + seed) % 4) * 2.2) * s
			local w = (1.6 + (si % 2) * 0.7) * s
			local coneCol = if isIce then Color3.fromRGB(168, 226, 248) else Color3.fromRGB(76, 82, 78)
			mkWedge(
				cav,
				"CaveStalactite",
				Vector3.new(w, len, w),
				attachCF * CFrame.new(math.cos(a) * rad, -len * 0.45, math.sin(a) * rad) * CFrame.Angles(math.pi + (si % 2 - 0.5) * 0.14, a, (si % 3 - 1) * 0.1),
				coneCol,
				wallMat,
				false
			)
		end
	end

	local function addCaveFloorCluster(at: CFrame, s: number, seed: number)
		local rockCol = if isIce then Color3.fromRGB(132, 194, 224) else Color3.fromRGB(66, 72, 68)
		local mossCol = if isIce then Color3.fromRGB(196, 234, 248) else Color3.fromRGB(62, 114, 68)
		local mossMat = if isIce then Enum.Material.Snow else Enum.Material.Grass
		local coralCols = {
			Color3.fromRGB(232, 92, 142),
			Color3.fromRGB(242, 148, 72),
			Color3.fromRGB(72, 204, 186),
			Color3.fromRGB(178, 112, 232),
		}
		for bi = 1, 3 do
			local a = bi * 2.1 + seed * 0.9
			local dist = (bi - 1) * 1.9 * s
			local bx, bz = math.cos(a) * dist, math.sin(a) * dist
			local bRad = (3.4 - bi * 0.55) * s
			local boulder = mkPart(cav, "CaveFloorRock", Vector3.new(bRad * 1.5, bRad * 1.1, bRad * 1.4), at * CFrame.new(bx, bRad * 0.25, bz) * CFrame.Angles(0, a, 0), rockCol, subMat, true)
			boulder.Shape = Enum.PartType.Ball
			local moss = mkPart(cav, "CaveFloorMoss", Vector3.new(bRad * 1.25, bRad * 0.45, bRad * 1.15), at * CFrame.new(bx, bRad * 0.62, bz) * CFrame.Angles(0, a * 0.5, 0), mossCol, mossMat, false)
			moss.Shape = Enum.PartType.Ball
			if bi <= 2 then
				local cCol = if isIce then Color3.fromRGB(120, 232, 255) else coralCols[(seed + bi) % #coralCols + 1]
				local coral = mkPart(cav, "CaveFloorCoral", Vector3.new(1.5 * s, 2.2 * s, 0.7 * s), at * CFrame.new(bx + 0.8 * s, bRad * 0.75 + 0.7 * s, bz) * CFrame.Angles(0.2 * bi, a, (bi - 1.5) * 0.25), cCol, if isIce then Enum.Material.Neon else Enum.Material.SmoothPlastic, false)
				coral.Shape = Enum.PartType.Ball
			end
		end
		mkWedge(cav, "CaveStalagmite", Vector3.new(1.5 * s, 3.8 * s, 1.5 * s), at * CFrame.new(-1.2 * s, 1.6 * s, 0.9 * s) * CFrame.Angles(0.1, seed, -0.12), rockCol, wallMat, false)
	end

	for i = 0, 9 do
		local ang = math.rad(-15 + i * 23)
		local cx = math.cos(ang) * (hx * 0.72)
		local cz = math.sin(ang) * (hz * 0.72)
		if i % 2 == 0 then
			addCrystalCluster(centre * CFrame.new(cx, 0, cz) * CFrame.Angles(0, -ang, 0), 0.95 + (i % 3) * 0.2, i % 4 == 0)
		end
		addCaveFloorCluster(centre * CFrame.new(cx * 0.92, 0, cz * 0.92), 0.9 + (i % 3) * 0.22, i + 1)
		addStalactiteCluster(centre * CFrame.new(cx * 0.58, roofH * 0.84, cz * 0.58), 0.95 + (i % 2) * 0.25, i + 3)
	end
	-- Extra interior ceiling stalactite clusters & entrance-flanking floor/crystal clusters (leaving -Z mouth wide open)
	for _, off in { Vector3.new(-hx * 0.25, roofH * 0.86, hz * 0.18), Vector3.new(hx * 0.25, roofH * 0.86, hz * 0.22), Vector3.new(0, roofH * 0.88, hz * 0.42) } do
		addStalactiteCluster(centre * CFrame.new(off), 1.15, math.floor(math.abs(off.X + off.Z)))
	end
	local mouthFlankX = math.max(26, hx * 0.44)
	for _, sx in { -1, 1 } do
		addCrystalCluster(centre * CFrame.new(sx * mouthFlankX, 0, -hz * 0.84), 1.2, true)
		addCaveFloorCluster(centre * CFrame.new(sx * (mouthFlankX - 2), 0, -hz * 0.66), 1.1, sx + 5)
	end

	-- 4. Back-Cave Discovery Shrine (+Z * 0.72) + Personal Thematic Interior & Surrounding Mini-Landscapes
	local shrineCF = centre * CFrame.new(0, 0, hz * 0.72)
	mkPart(cav, "CaveRelicPedestal", Vector3.new(12, 2.2, 10), shrineCF * CFrame.new(0, 1.1, 0), Color3.fromRGB(82, 86, 84), Enum.Material.Cobblestone, true)
	addCrystalCluster(shrineCF * CFrame.new(0, 2.2, 0), 1.35, true)

	local function addLandmarkIslet(off: Vector3, rad: number, mat: Enum.Material)
		local p = (centre * CFrame.new(off)).Position
		Terrain:FillBall(Vector3.new(p.X, seaY - 1, p.Z), rad, mat)
		Terrain:FillCylinder(CFrame.new(p.X, (seaY - 23), p.Z), 44, rad * 0.85, Enum.Material.Rock)
	end

	if id == "PuttPutt" then
		-- Intelligent Boss Territory: 18th-Hole Trophy Shrine, Giant Crossed Putters, Putting Carpet & Sandtrap Islets
		mkPart(cav, "PuttingCarpet", Vector3.new(26, 0.35, 34), centre * CFrame.new(0, 0.22, hz * 0.36), Color3.fromRGB(48, 168, 86), Enum.Material.Fabric, false)
		mkPart(cav, "TrophyPedestal", Vector3.new(7, 4.5, 7), centre * CFrame.new(0, 2.25, hz * 0.58), Color3.fromRGB(218, 188, 92), Enum.Material.Marble, true)
		mkPart(cav, "GiantTrophyCup", Vector3.new(4.2, 5.2, 4.2), centre * CFrame.new(0, 7.0, hz * 0.58), Color3.fromRGB(255, 214, 78), Enum.Material.Metal, false).Shape = Enum.PartType.Cylinder
		for gi, off in { Vector3.new(-hx * 0.45, 0, -hz * 0.2), Vector3.new(hx * 0.45, 0, hz * 0.15), Vector3.new(-hx * 0.35, 0, hz * 0.45) } do
			local gf = centre * CFrame.new(off)
			mkPart(cav, "GolfCup", Vector3.new(0.8, 3.6, 3.6), gf * CFrame.new(0, 0.2, 0) * CFrame.Angles(0, 0, math.pi * 0.5), Color3.fromRGB(28, 32, 34), Enum.Material.SmoothPlastic, false).Shape = Enum.PartType.Cylinder
			mkPart(cav, "GolfFlagPole", Vector3.new(0.45, 16, 0.45), gf * CFrame.new(0, 8, 0), Color3.fromRGB(245, 245, 245), Enum.Material.Metal, true)
			mkWedge(cav, "GolfPennant", Vector3.new(0.3, 4.2, 6.2), gf * CFrame.new(0, 14, 3.1) * CFrame.Angles(0, math.pi * 0.5, 0), Color3.fromRGB(255, 68, 56), Enum.Material.Fabric, false)
			local ball = mkPart(cav, "GiantGolfBall", Vector3.new(4.2, 4.2, 4.2), gf * CFrame.new(6, 2.1, -4), Color3.fromRGB(250, 250, 252), Enum.Material.SmoothPlastic, true)
			ball.Shape = Enum.PartType.Ball
		end
		addLandmarkIslet(Vector3.new(-hx - 34, 0, -hz * 0.55), 14, Enum.Material.Sand)
		addLandmarkIslet(Vector3.new(hx + 34, 0, -hz * 0.45), 14, Enum.Material.Grass)
	elseif id == "Cartzilla" then
		-- Intelligent Boss Territory: SuperMart Hoard Throne, Pallet Towers, Glowing "AISLE 1" Neon & Checkout Counters
		mkPart(cav, "ManagerPalletThrone", Vector3.new(18, 2.8, 14), centre * CFrame.new(0, 1.4, hz * 0.56), Color3.fromRGB(162, 118, 68), Enum.Material.WoodPlanks, true)
		mkPart(cav, "NeonAisleBanner", Vector3.new(16, 2.6, 1.0), centre * CFrame.new(0, 14, hz * 0.64), Color3.fromRGB(255, 86, 68), Enum.Material.Neon, false)
		for ci, off in { Vector3.new(-hx * 0.48, 0, -hz * 0.25), Vector3.new(hx * 0.48, 0, hz * 0.2) } do
			local cf2 = centre * CFrame.new(off)
			mkPart(cav, "CheckoutCounter", Vector3.new(12, 4.2, 4.5), cf2 * CFrame.new(0, 2.1, 0), Color3.fromRGB(214, 66, 56), Enum.Material.SmoothPlastic, true)
			mkPart(cav, "SupplyCrateStack", Vector3.new(5.5, 6.5, 5.5), cf2 * CFrame.new(0, 3.25, 6.5), Color3.fromRGB(78, 138, 208), Enum.Material.WoodPlanks, true)
			mkPart(cav, "AisleNeon", Vector3.new(8, 1.4, 0.8), cf2 * CFrame.new(0, 9.5, 0), Color3.fromRGB(255, 210, 82), Enum.Material.Neon, false)
		end
		addLandmarkIslet(Vector3.new(-hx - 32, 0, -hz * 0.5), 15, Enum.Material.Concrete)
		addLandmarkIslet(Vector3.new(hx + 32, 0, -hz * 0.4), 13, Enum.Material.Concrete)
	elseif id == "BigRed" then
		-- Intelligent Boss Territory: Firehouse Hose-Coil Shrine, Brass Pole, Fire Hydrants & Emergency Beacons
		mkPart(cav, "FirehouseBrassPole", Vector3.new(1.4, 28, 1.4), centre * CFrame.new(0, 14, hz * 0.56), Color3.fromRGB(238, 198, 76), Enum.Material.Metal, true).Shape = Enum.PartType.Cylinder
		mkPart(cav, "HoseReelPedestal", Vector3.new(10, 2.4, 10), centre * CFrame.new(0, 1.2, hz * 0.56), Color3.fromRGB(168, 48, 42), Enum.Material.Brick, true)
		for fi, off in { Vector3.new(-hx * 0.45, 0, -hz * 0.2), Vector3.new(hx * 0.45, 0, -hz * 0.2), Vector3.new(0, 0, hz * 0.45) } do
			local ff = centre * CFrame.new(off)
			mkPart(cav, "FireHydrant", Vector3.new(2.6, 5.2, 2.6), ff * CFrame.new(0, 2.6, 0), Color3.fromRGB(220, 44, 38), Enum.Material.Metal, true).Shape = Enum.PartType.Cylinder
			mkPart(cav, "EmergencyBeacon", Vector3.new(1.8, 1.8, 1.8), ff * CFrame.new(0, 5.8, 0), Color3.fromRGB(255, 82, 48), Enum.Material.Neon, false).Shape = Enum.PartType.Ball
		end
		addLandmarkIslet(Vector3.new(-hx - 30, 0, -hz * 0.55), 14, Enum.Material.Basalt)
	elseif id == "Gulp" then
		-- Intelligent Boss Territory: Gator Sunning Throne, Collected Pool Trophy Wall, Surfboards, Loungers & Tiki Torches
		mkPart(cav, "GatorSunningDais", Vector3.new(22, 2.6, 16), centre * CFrame.new(0, 1.3, hz * 0.56), Color3.fromRGB(168, 128, 82), Enum.Material.WoodPlanks, true)
		mkPart(cav, "GatorTrophyFloatRing", Vector3.new(1.8, 9.5, 9.5), centre * CFrame.new(0, 7.5, hz * 0.68) * CFrame.Angles(0, math.pi * 0.5, 0), Color3.fromRGB(56, 212, 244), Enum.Material.SmoothPlastic, false).Shape = Enum.PartType.Cylinder
		for _, sx in { -1, 1 } do
			local uf = centre * CFrame.new(sx * hx * 0.44, 0, -hz * 0.22)
			mkPart(cav, "UmbrellaPole", Vector3.new(0.7, 13, 0.7), uf * CFrame.new(0, 6.5, 0), Color3.fromRGB(235, 225, 200), Enum.Material.Wood, true)
			mkPart(cav, "UmbrellaCanopy", Vector3.new(1.8, 14, 14), uf * CFrame.new(0, 13, 0) * CFrame.Angles(0, 0, math.pi * 0.5), if sx < 0 then Color3.fromRGB(255, 92, 68) else Color3.fromRGB(56, 188, 240), Enum.Material.Fabric, false).Shape = Enum.PartType.Cylinder
			mkPart(cav, "BeachLounger", Vector3.new(4.0, 1.4, 8.6), uf * CFrame.new(sx * 5.2, 0.7, 2.5) * CFrame.Angles(0, math.rad(sx * -18), 0), Color3.fromRGB(244, 240, 228), Enum.Material.Fabric, true)
			mkPart(cav, "TrophySurfboard", Vector3.new(2.8, 11.5, 0.55), uf * CFrame.new(-sx * 3.5, 5.5, hz * 0.52) * CFrame.Angles(0.15, math.rad(sx * 16), math.rad(sx * 12)), if sx < 0 then Color3.fromRGB(255, 198, 68) else Color3.fromRGB(72, 224, 188), Enum.Material.SmoothPlastic, false)
			mkPart(cav, "TikiTorchPost", Vector3.new(0.6, 8.5, 0.6), uf * CFrame.new(-sx * 6.5, 4.25, -4.5), Color3.fromRGB(118, 78, 46), Enum.Material.Wood, true)
			local flame = mkPart(cav, "TikiFlame", Vector3.new(1.3, 1.6, 1.3), uf * CFrame.new(-sx * 6.5, 9.0, -4.5), Color3.fromRGB(255, 168, 64), Enum.Material.Neon, false)
			flame.Shape = Enum.PartType.Ball
			local tl = Instance.new("PointLight")
			tl.Color, tl.Range, tl.Brightness, tl.Shadows = Color3.fromRGB(255, 178, 86), 34, 1.5, false
			tl.Parent = flame
		end
		addLandmarkIslet(Vector3.new(-hx - 34, 0, -hz * 0.5), 15, Enum.Material.Sand)
		addLandmarkIslet(Vector3.new(hx + 34, 0, -hz * 0.5), 15, Enum.Material.Sand)
	elseif id == "Pelly" then
		-- Intelligent Boss Territory: Giant Driftwood Pelican Nest Hoard, Buoy Garlands, Bait Barrels & Shrimp Crates
		for ni = 1, 10 do
			local na = (ni / 10) * math.pi * 2
			mkPart(cav, "PelicanNestLog", Vector3.new(7.5, 2.2, 2.6), centre * CFrame.new(math.cos(na) * 11, 1.1, hz * 0.52 + math.sin(na) * 9) * CFrame.Angles(0, -na, 0.12), Color3.fromRGB(118, 84, 48), Enum.Material.Wood, true)
		end
		for bi, off in { Vector3.new(-hx * 0.45, 0, -hz * 0.2), Vector3.new(hx * 0.45, 0, hz * 0.1) } do
			local bf = centre * CFrame.new(off)
			mkPart(cav, "BaitCrate", Vector3.new(5.5, 4.2, 5.5), bf * CFrame.new(0, 2.1, 0), Color3.fromRGB(138, 96, 56), Enum.Material.WoodPlanks, true)
			mkPart(cav, "SteelDrum", Vector3.new(4.5, 3.2, 3.2), bf * CFrame.new(5.5, 2.25, 1) * CFrame.Angles(0, 0, math.pi * 0.5), Color3.fromRGB(168, 72, 48), Enum.Material.CorrodedMetal, true).Shape = Enum.PartType.Cylinder
		end
		addLandmarkIslet(Vector3.new(-hx - 34, 0, -hz * 0.5), 14, Enum.Material.Rock)
	elseif id == "Keeper" then
		-- Intelligent Boss Territory: Ship's Wheel Helm Shrine, Brass Storm Lanterns & Jagged Basalt Sea-Stacks
		mkPart(cav, "ShipHelmStand", Vector3.new(4.5, 6.0, 4.5), centre * CFrame.new(0, 3.0, hz * 0.56), Color3.fromRGB(96, 68, 42), Enum.Material.Wood, true)
		mkPart(cav, "ShipWheel", Vector3.new(1.2, 7.5, 7.5), centre * CFrame.new(0, 6.5, hz * 0.53) * CFrame.Angles(0, math.pi * 0.5, 0), Color3.fromRGB(186, 146, 68), Enum.Material.Metal, false).Shape = Enum.PartType.Cylinder
		for _, sx in { -1, 1 } do
			local kf = centre * CFrame.new(sx * hx * 0.42, 0, -hz * 0.2)
			mkPart(cav, "LighthouseBeaconPost", Vector3.new(2.2, 12, 2.2), kf * CFrame.new(0, 6, 0), Color3.fromRGB(78, 86, 92), Enum.Material.Metal, true)
			mkPart(cav, "FresnelOrb", Vector3.new(3.2, 3.2, 3.2), kf * CFrame.new(0, 12.8, 0), Color3.fromRGB(140, 240, 255), Enum.Material.Neon, false).Shape = Enum.PartType.Ball
		end
		addLandmarkIslet(Vector3.new(-hx - 34, 0, -hz * 0.5), 14, Enum.Material.Basalt)
		addLandmarkIslet(Vector3.new(hx + 34, 0, -hz * 0.5), 14, Enum.Material.Basalt)
	elseif isIce then
		-- Giant Striped Candy-Cane Pillars, Gift Stacks, Frost Braziers & Iceberg Islets
		for _, sx in { -1, 1 } do
			local cf2 = centre * CFrame.new(sx * hx * 0.42, 0, -hz * 0.48)
			mkPart(cav, "CandyCanePost", Vector3.new(2.6, 18, 2.6), cf2 * CFrame.new(0, 9, 0), Color3.fromRGB(224, 46, 54), Enum.Material.SmoothPlastic, true).Shape = Enum.PartType.Cylinder
			mkPart(cav, "FrostGift", Vector3.new(6.5, 5.5, 6.5), cf2 * CFrame.new(sx * 7, 2.75, 4) * CFrame.Angles(0, sx * 0.4, 0), if sx < 0 then Color3.fromRGB(220, 48, 56) else Color3.fromRGB(48, 178, 96), Enum.Material.SmoothPlastic, true)
		end
		addLandmarkIslet(Vector3.new(-hx - 36, 0, -hz * 0.55), 16, Enum.Material.Ice)
		addLandmarkIslet(Vector3.new(hx + 36, 0, -hz * 0.55), 16, Enum.Material.Ice)
	end

	-- 5. Monumental themed Entrance Portal Archway + Grounded Perimeter Interior Storytelling
	local anchorY = seabedAnchorY(seaY)
	LairDecor.DecorateCaveEntrance(cav, id, centre, half, seaY, anchorY, isIce)
	LairDecor.DecorateCaveInterior(cav, id, centre, half, seaY, isIce)

	cav.Parent = parent
end

function BiomeWorld.BuildFrostbiteMap(biome: Model, centre: CFrame, seaY: number, topY: number)
	-- Delete old flat-circle shelf & square-box conifer parts so zero flat legacy silhouette remains
	local killNames: { [string]: boolean } = {
		Bough = true, SnowCap = true, TreeSnowBase = true, TreeStar = true,
		SnowShelf = true, IceShelf = true, GlacierFace = true, IceBase = true,
		IceCrystal = true, Trunk = true, LightBulb = true, Snowdrift = true,
		FrostbiteGlacierOverhaul = true, PineTree = true, Tree = true,
	}
	for _, ch in biome:GetChildren() do
		if killNames[ch.Name] then
			ch:Destroy()
		end
	end

	-- 1. Sculpt HUMONGOUS ~5x area (370x370+ studs) Open-World Christmas Peninsula descending cleanly to seabedY
	local arenaHalf = Vector2.new(185, 185)
	BiomeWorld.SculptIsland(centre, arenaHalf, seaY, topY, Enum.Material.Snow, Enum.Material.Rock, 22, 34, 2026)

	-- Crisp walkable central snow plaza seamlessly merged inside Terrain snow ridges
	local floor = mkPart(
		biome,
		"ArcticWalkPlateau",
		Vector3.new(2.2, 320, 320),
		centre * CFrame.new(0, -1.1, 0) * CFrame.Angles(0, 0, math.pi * 0.5),
		Color3.fromRGB(228, 240, 250),
		Enum.Material.Snow,
		true
	)
	floor.Shape = Enum.PartType.Cylinder

	local decor = Instance.new("Model")
	decor.Name = "FrostbiteWorldMap"

	-- 2. Giant Centerpiece Christmas Tree Plaza (conical layered boughs, ornaments, golden star, gift piles & warm plaza benches)
	local treeCF = centre * CFrame.new(0, 0, -48)
	mkPart(decor, "XmasTreeTrunk", Vector3.new(14, 5.0, 5.0), treeCF * CFrame.new(0, 7, 0) * CFrame.Angles(0, 0, math.pi * 0.5), Color3.fromRGB(92, 56, 34), Enum.Material.Wood, true).Shape = Enum.PartType.Cylinder
	for tier = 1, 6 do
		local dia = 29 - tier * 3.8
		local y = 9 + tier * 6.0
		local bough = mkPart(decor, "XmasTreeTier", Vector3.new(5.2, dia, dia), treeCF * CFrame.new(0, y, 0) * CFrame.Angles(0, 0, math.pi * 0.5), Color3.fromRGB(24, 108, 56), Enum.Material.Grass, true)
		bough.Shape = Enum.PartType.Cylinder
		local snowCap = mkPart(decor, "XmasTreeSnow", Vector3.new(1.6, dia * 0.86, dia * 0.86), treeCF * CFrame.new(0, y + 2.2, 0) * CFrame.Angles(0, 0, math.pi * 0.5), Color3.fromRGB(238, 246, 255), Enum.Material.Snow, false)
		snowCap.Shape = Enum.PartType.Cylinder
		local orbCol = if tier % 2 == 0 then Color3.fromRGB(255, 76, 68) else Color3.fromRGB(255, 214, 88)
		for oi = 1, 6 do
			local oa = oi * (math.pi / 3) + tier * 0.45
			local orb = mkPart(decor, "XmasOrnament", Vector3.new(1.8, 1.8, 1.8), treeCF * CFrame.new(math.cos(oa) * (dia * 0.48), y - 0.8, math.sin(oa) * (dia * 0.48)), orbCol, Enum.Material.Neon, false)
			orb.Shape = Enum.PartType.Ball
		end
	end
	for gi = 1, 8 do
		local ga = gi * (math.pi / 4)
		local gr = 12 + (gi % 2) * 3.5
		local gCol = if gi % 3 == 0 then Color3.fromRGB(218, 48, 56) elseif gi % 3 == 1 then Color3.fromRGB(48, 174, 92) else Color3.fromRGB(236, 186, 64)
		mkPart(decor, "TreePlazaGift", Vector3.new(4.2, 3.6, 4.2), treeCF * CFrame.new(math.cos(ga) * gr, 1.8, math.sin(ga) * gr) * CFrame.Angles(0, ga, 0), gCol, Enum.Material.SmoothPlastic, true)
	end
	for _, bx in { -28, 28 } do
		local bcf = treeCF * CFrame.new(bx, 0, 8) * CFrame.Angles(0, math.rad(if bx < 0 then 28 else -28), 0)
		mkPart(decor, "PlazaBench", Vector3.new(8.5, 1.8, 3.2), bcf * CFrame.new(0, 0.9, 0), Color3.fromRGB(118, 76, 44), Enum.Material.WoodPlanks, true)
		mkPart(decor, "PlazaBenchBack", Vector3.new(8.5, 2.2, 0.7), bcf * CFrame.new(0, 2.2, 1.2), Color3.fromRGB(118, 76, 44), Enum.Material.WoodPlanks, true)
	end
	local star = mkPart(decor, "XmasStar", Vector3.new(4.2, 4.2, 4.2), treeCF * CFrame.new(0, 46, 0) * CFrame.Angles(0.3, 0.5, 0.2), Color3.fromRGB(255, 224, 92), Enum.Material.Neon, false)
	local starLight = Instance.new("PointLight")
	starLight.Color, starLight.Range, starLight.Brightness = Color3.fromRGB(255, 224, 120), 60, 2.6
	starLight.Parent = star

	-- 3. Candy-Cane Promenade, Glowing Frost Braziers & Wrapped Gift Piles leading from Harbor (-Z) to Glacier Cavern (+Z)
	for zi = -125, -25, 25 do
		for _, sx in { -1, 1 } do
			local postCF = centre * CFrame.new(sx * 22, 0, zi)
			local post = mkPart(decor, "CandyCaneArchPost", Vector3.new(2.4, 15, 2.4), postCF * CFrame.new(0, 7.5, 0), Color3.fromRGB(224, 44, 52), Enum.Material.SmoothPlastic, true)
			post.Shape = Enum.PartType.Cylinder
			mkPart(decor, "CandyCaneStripe", Vector3.new(2.6, 3.2, 2.6), postCF * CFrame.new(0, 10, 0), Color3.fromRGB(248, 248, 252), Enum.Material.SmoothPlastic, false)
			local lamp = mkPart(decor, "PromenadeLantern", Vector3.new(2.0, 2.0, 2.0), postCF * CFrame.new(0, 15.8, 0), Color3.fromRGB(255, 212, 118), Enum.Material.Neon, false)
			lamp.Shape = Enum.PartType.Ball
			if zi % 50 == 0 then
				local pl = Instance.new("PointLight")
				pl.Color, pl.Range, pl.Brightness = Color3.fromRGB(255, 212, 118), 52, 2.0
				pl.Parent = lamp
			end
			mkPart(decor, "GiftBox", Vector3.new(5.2, 4.2, 5.2), postCF * CFrame.new(sx * 5.5, 2.1, 3) * CFrame.Angles(0, sx * 0.35, 0), if sx < 0 then Color3.fromRGB(218, 48, 56) else Color3.fromRGB(48, 174, 92), Enum.Material.SmoothPlastic, true)
		end
	end

	-- 4. Towering Glacier Peaks & Crystalline Ice Ridge grounded cleanly onto solid snow perimeter (clear of cave mouth & sky!)
	for i = 1, 12 do
		local ang = math.rad(-158 + (i - 1) * 12.2)
		local lx, lz = math.cos(ang), math.sin(ang)
		local dist = 128 + (i % 3) * 16
		local relX, relZ = lx * dist, lz * dist
		if relZ > -28 and math.abs(relX) < 118 then
			continue
		end
		local wp = (centre * CFrame.new(relX, 0, relZ)).Position
		local hit = workspace:Raycast(Vector3.new(wp.X, topY + 60, wp.Z), Vector3.new(0, -110, 0), getTerrainRayParams())
		if hit and hit.Material ~= Enum.Material.Water and hit.Position.Y >= seaY + 0.2 then
			local h = 34 + (i % 3) * 10
			BiomeWorld.BuildGlacierPeak(decor, Vector3.new(wp.X, hit.Position.Y - 2, wp.Z), h, 18 + (i % 3) * 4, ang)
		end
	end

	-- 5. Organic Fluted Snow-Draped Pines across open flanks & outer snow ridges (clear of the Glacier Cave dome!)
	for i = 1, 28 do
		local a = math.rad(-168 + (i - 1) * 12.4)
		local lx, lz = math.cos(a), math.sin(a)
		local r = 104 + (i % 4) * 18
		local relX, relZ = lx * r, lz * r
		if relZ > -28 and math.abs(relX) < 118 then
			continue
		end
		local wp = (centre * CFrame.new(relX, 0, relZ)).Position
		local hit = workspace:Raycast(Vector3.new(wp.X, topY + 60, wp.Z), Vector3.new(0, -110, 0), getTerrainRayParams())
		if hit and hit.Material ~= Enum.Material.Water and hit.Position.Y >= seaY + 0.2 then
			BiomeWorld.BuildFrostPine(decor, Vector3.new(wp.X, hit.Position.Y - 0.6, wp.Z), 1.15 + (i % 3) * 0.25, i * 17, i % 2 == 0)
		end
	end

	-- 6. Discoverable Christmas Village Cabins, Toy Workshop, Snowmen & Grounded Coastal Wrecks (clear of cave wall!)
	local frostAnchorY = seabedAnchorY(seaY)
	for _, cab in {
		{ -122, -68, 28, 24, 16, 12 }, { 122, -72, -26, 22, 16, 12 }, { -138, 8, 52, 20, 14, 11 }, { 138, 8, -48, 20, 14, 11 },
	} do
		buildGableBuilding(
			decor,
			centre * CFrame.new(cab[1], 0.2, cab[2]) * CFrame.Angles(0, math.rad(cab[3]), 0),
			cab[4], cab[5], cab[6],
			Color3.fromRGB(122, 82, 56), Enum.Material.WoodPlanks, Color3.fromRGB(168, 46, 48), Color3.fromRGB(255, 208, 120), true, frostAnchorY
		)
	end
	for _, sm in { Vector3.new(-38, 0, -78), Vector3.new(38, 0, -78), Vector3.new(-74, 0, -14), Vector3.new(74, 0, -14) } do
		local scf = centre * CFrame.new(sm)
		mkPart(decor, "SnowmanBase", Vector3.new(5.2, 5.2, 5.2), scf * CFrame.new(0, 2.6, 0), Color3.fromRGB(242, 248, 255), Enum.Material.Snow, true).Shape = Enum.PartType.Ball
		mkPart(decor, "SnowmanMid", Vector3.new(3.8, 3.8, 3.8), scf * CFrame.new(0, 6.2, 0), Color3.fromRGB(242, 248, 255), Enum.Material.Snow, true).Shape = Enum.PartType.Ball
		mkPart(decor, "SnowmanHead", Vector3.new(2.6, 2.6, 2.6), scf * CFrame.new(0, 8.8, 0), Color3.fromRGB(242, 248, 255), Enum.Material.Snow, true).Shape = Enum.PartType.Ball
		mkPart(decor, "SnowmanHat", Vector3.new(2.8, 1.8, 2.8), scf * CFrame.new(0, 10.6, 0), Color3.fromRGB(32, 34, 40), Enum.Material.Fabric, false)
	end
	for _, sx in { -1, 1 } do
		local boatCF = centre * CFrame.new(sx * 206, -(topY - seaY) - 1, -108)
		local p = boatCF.Position
		local shoalH = math.max(12, seaY - frostAnchorY + 2)
		mkPart(decor, "FrostShoalAnchor", Vector3.new(22, shoalH, 26), CFrame.new(p.X, seaY - shoalH * 0.5, p.Z), Color3.fromRGB(78, 92, 104), Enum.Material.Rock, true)
		placeRSAsset(decor, "HalfSunkShrimpBoat", boatCF * CFrame.Angles(0, math.rad(sx * -48), math.rad(sx * 14)), 1.5, true)
	end
	placeRSAsset(decor, "CoastalSurvivorHut", centre * CFrame.new(-134, 0, -96) * CFrame.Angles(0, math.rad(42), 0), 1.15, true)

	-- 7. Grand Glacier Ice-Cavern Vault at the back (+Z) + Festive Promenade + Surrounding Glacial Seafloor Reefs
	LairDecor.DecorateFrostbitePromenade(decor, centre, seaY, topY, frostAnchorY)
	buildBossCaveCavern(decor, "Snow", centre * CFrame.new(0, 0, 68), Vector2.new(92, 86), seaY, true)
	BiomeWorld.PopulateSeabed(decor, centre, 195, seaY, 31415)
	decor.Parent = biome
end

-- Replaces old UpdateBoss flat rectangle plates & box walls with full custom Terrain islands & landmark sets!
function BiomeWorld.BuildCoastalBossMap(lair: Model, id: string, centre: CFrame, half: Vector2, seaY: number)
	-- Delete uniform plain rectangle walls, boxy slabs & industrial lid clutter
	for _, d in lair:GetDescendants() do
		if d.Name:find("LairWall") or d.Name:find("Gantry") or d.Name == "SeabedCaisson" or d.Name == "SeabedPiling" or d.Name == "SeabedBoulder" or d.Name == "UnderwaterKelp" or d.Name == "ReefCoral" or d.Name == "ArenaFloodLamp" then
			d:Destroy()
		end
	end
	local deckPart = lair:FindFirstChild("Deck")
	if deckPart and deckPart:IsA("BasePart") then
		-- Hide rectangular slab edges visually while preserving exact combat floor collision surface inside island Terrain!
		deckPart.Transparency = 1
	end

	local floorTopY = centre.Position.Y
	local topMat = Enum.Material.Sand
	local subMat = Enum.Material.Rock
	if id == "PuttPutt" then
		topMat = Enum.Material.Grass
	elseif id == "Cartzilla" or id == "BigRed" then
		topMat = Enum.Material.Concrete
		subMat = Enum.Material.Slate
	elseif id == "Keeper" then
		topMat = Enum.Material.Rock
		subMat = Enum.Material.Basalt
	end

	-- 1. Sculpt real organic coastal island + seabed drop down to seaY - 46 (wider than interior disc so nothing overhangs underwater)
	BiomeWorld.SculptIsland(centre, half * 1.15, seaY, floorTopY, topMat, subMat, 14, if id == "Keeper" then 22 else 14, string.byte(id, 1) * 97)

	-- Flush organic coastal plaza surface over Terrain interior so boss fights have clean thematic ground
	local mapModel = Instance.new("Model")
	mapModel.Name = "CustomBiomeMap_" .. id
	local plazaCol = if id == "PuttPutt" then Color3.fromRGB(76, 152, 68)
		elseif id == "Gulp" then Color3.fromRGB(224, 202, 146)
		elseif id == "Pelly" then Color3.fromRGB(134, 98, 66)
		elseif id == "Keeper" then Color3.fromRGB(98, 102, 94)
		else Color3.fromRGB(108, 110, 114)
	local plazaMat = if id == "Pelly" then Enum.Material.WoodPlanks elseif id == "PuttPutt" then Enum.Material.Grass elseif id == "Gulp" then Enum.Material.Sand elseif id == "Keeper" then Enum.Material.Slate else Enum.Material.Concrete
	local plazaDisc = mkPart(mapModel, "OrganicPlazaDisc", Vector3.new(1.2, half.X * 1.48, half.Y * 1.48), centre * CFrame.new(0, -0.58, 0) * CFrame.Angles(0, 0, math.pi * 0.5), plazaCol, plazaMat, true)
	plazaDisc.Shape = Enum.PartType.Cylinder

	-- 2. Custom Multi-Building Biome Map Architecture (unique silhouettes & warm coastal lights)
	local hx, hz = half.X, half.Y
	local function addLantern(at: CFrame, col: Color3?)
		local c = col or Color3.fromRGB(255, 212, 138)
		mkPart(mapModel, "LanternPost", Vector3.new(0.8, 12, 0.8), at * CFrame.new(0, 6, 0), Color3.fromRGB(58, 52, 46), Enum.Material.Metal, true)
		local lamp = mkPart(mapModel, "LanternHead", Vector3.new(1.8, 1.8, 1.8), at * CFrame.new(0, 12.2, 0), c, Enum.Material.Neon, false)
		local pl = Instance.new("PointLight")
		pl.Range = 54
		pl.Brightness = 2.2
		pl.Color = c
		pl.Parent = lamp
	end

	for _, corner in {
		Vector3.new(-hx * 0.85, 0, -hz * 0.78),
		Vector3.new(hx * 0.85, 0, -hz * 0.78),
		Vector3.new(-hx * 0.85, 0, hz * 0.78),
		Vector3.new(hx * 0.85, 0, hz * 0.78),
	} do
		addLantern(centre * CFrame.new(corner), if id == "Keeper" then Color3.fromRGB(140, 235, 255) else Color3.fromRGB(255, 216, 148))
	end

	local anchorY = seabedAnchorY(seaY)
	local function placeAnchoredShoreAsset(assetName: string, offsetX: number, offsetZ: number, yawDeg: number, rollDeg: number, scale: number)
		local wp = (centre * CFrame.new(offsetX, 0, offsetZ)).Position
		local surfY = math.min(seaY - 1.2, terrainTopAt(wp.X, wp.Z, seaY - 2.5, seaY))
		local colH = math.max(8, surfY - anchorY + 2)
		mkPart(mapModel, assetName .. "SeabedAnchor", Vector3.new(12, colH, 12), CFrame.new(wp.X, surfY - colH * 0.5 + 0.6, wp.Z), Color3.fromRGB(68, 74, 70), Enum.Material.Rock, true)
		placeRSAsset(mapModel, assetName, CFrame.new(wp.X, surfY, wp.Z) * centre.Rotation * CFrame.Angles(0, math.rad(yawDeg), math.rad(rollDeg)), scale, true)
	end

	-- Place coastal outpost buildings cleanly along open front-flank aprons (-Z side, completely clear of the +Z cave arc walls!)
	if id == "Cartzilla" then
		-- Ruined Strip-Mall SuperMart Plaza + Storefront + Survivor Outpost
		buildGableBuilding(mapModel, centre * CFrame.new(-hx * 0.72, 0, -hz * 0.58) * CFrame.Angles(0, math.rad(28), 0), 30, 14, 15, Color3.fromRGB(218, 214, 202), Enum.Material.Concrete, Color3.fromRGB(196, 62, 54), Color3.fromRGB(255, 218, 140), false, anchorY)
		buildGableBuilding(mapModel, centre * CFrame.new(hx * 0.74, 0, -hz * 0.54) * CFrame.Angles(0, math.rad(-30), 0), 22, 12, 12, Color3.fromRGB(196, 202, 208), Enum.Material.Concrete, Color3.fromRGB(58, 108, 178), Color3.fromRGB(140, 224, 255), false, anchorY)
		placeRSAsset(mapModel, "CoastalSurvivorHut", centre * CFrame.new(-hx * 0.92, 0, -hz * 0.25) * CFrame.Angles(0, math.rad(55), 0), 1.05, true)
		placeRSAsset(mapModel, "RustedHighwaySign", centre * CFrame.new(hx * 0.92, -0.5, -hz * 0.3) * CFrame.Angles(0, math.rad(-32), 0), 1.3, true)
	elseif id == "BigRed" then
		-- Coastal Brick Firehouse + Hose Drying Tower + Outer Seawall
		buildGableBuilding(mapModel, centre * CFrame.new(hx * 0.72, 0, -hz * 0.56) * CFrame.Angles(0, math.rad(-32), 0), 36, 15, 16, Color3.fromRGB(168, 56, 48), Enum.Material.Brick, Color3.fromRGB(64, 68, 76), Color3.fromRGB(255, 196, 110), false, anchorY)
		mkPart(mapModel, "FireHoseTower", Vector3.new(10, 34, 10), centre * CFrame.new(-hx * 0.76, 17, -hz * 0.54), Color3.fromRGB(154, 52, 46), Enum.Material.Brick, true)
		local siren = mkPart(mapModel, "FireBeacon", Vector3.new(3.2, 2.6, 3.2), centre * CFrame.new(-hx * 0.76, 35.3, -hz * 0.54), Color3.fromRGB(255, 70, 50), Enum.Material.Neon, false)
		siren.Shape = Enum.PartType.Ball
		placeAnchoredShoreAsset("AlgaeRustedSeawall", -hx * 1.24, -hz * 0.32, 88, 0, 1.45)
	elseif id == "Keeper" then
		-- Craggy Coastal Basalt Archipelago + Keeper's Shingled Cottage + Impaled Outer Shrimp Wreck & Broken Pier
		buildGableBuilding(mapModel, centre * CFrame.new(-hx * 0.72, 0, -hz * 0.56) * CFrame.Angles(0, math.rad(26), 0), 22, 14, 11, Color3.fromRGB(224, 218, 204), Enum.Material.Plaster, Color3.fromRGB(122, 62, 52), Color3.fromRGB(120, 236, 255), false, anchorY)
		placeAnchoredShoreAsset("HalfSunkShrimpBoat", hx * 1.24, -hz * 0.45, -42, 16, 1.35)
		placeAnchoredShoreAsset("BrokenCoastalPier", -hx * 1.24, -hz * 0.35, 95, 0, 1.3)
	elseif id == "Gulp" then
		-- Tropical Flooded Splash Cove Lagoon + Cabana + Outer Shoreline Mangroves + Palms
		buildGableBuilding(mapModel, centre * CFrame.new(-hx * 0.72, 0, -hz * 0.58) * CFrame.Angles(0, math.rad(24), 0), 20, 12, 10, Color3.fromRGB(238, 204, 146), Enum.Material.WoodPlanks, Color3.fromRGB(34, 168, 214), Color3.fromRGB(255, 226, 150), false, anchorY)
		placeRSAsset(mapModel, "CoastalLifeguardTower", centre * CFrame.new(hx * 0.72, 0, -hz * 0.52) * CFrame.Angles(0, math.rad(-38), 0), 1.15, true)
		placeAnchoredShoreAsset("CoastalMangroveCluster", -hx * 1.22, -hz * 0.28, 15, 0, 1.4)
		placeRSAsset(mapModel, "StormCoastalPalm", centre * CFrame.new(hx * 0.88, 0, -hz * 0.25), 1.25, true)
		placeRSAsset(mapModel, "StormCoastalPalm", centre * CFrame.new(-hx * 0.88, 0, -hz * 0.32), 1.15, true)
	elseif id == "PuttPutt" then
		-- Rolling Gator Golf Island + Clubhouse Shack + Mangrove Bunker + Windmill Ruin
		buildGableBuilding(mapModel, centre * CFrame.new(hx * 0.72, 0, -hz * 0.58) * CFrame.Angles(0, math.rad(-26), 0), 24, 14, 10, Color3.fromRGB(168, 218, 174), Enum.Material.WoodPlanks, Color3.fromRGB(214, 96, 62), Color3.fromRGB(255, 226, 140), false, anchorY)
		if not placeRSAsset(mapModel, "BiomeDestroyedWindmill", centre * CFrame.new(-hx * 0.76, 0, -hz * 0.52) * CFrame.Angles(0, math.rad(30), 0), 1.2, true) then
			buildGableBuilding(mapModel, centre * CFrame.new(-hx * 0.76, 0, -hz * 0.52), 12, 12, 16, Color3.fromRGB(218, 206, 186), Enum.Material.WoodPlanks, Color3.fromRGB(168, 72, 54), Color3.fromRGB(255, 220, 140), false, anchorY)
		end
		placeAnchoredShoreAsset("CoastalMangroveCluster", -hx * 1.22, -hz * 0.35, -20, 0, 1.35)
		placeRSAsset(mapModel, "StormCoastalPalm", centre * CFrame.new(hx * 0.88, 0, -hz * 0.24), 1.2, true)
	else -- Pelly (Shrimp Docks)
		-- Multi-level Timber Shrimp Wharf + Bait Market + Ice House + Moored Outer Trawler & Pier
		buildGableBuilding(mapModel, centre * CFrame.new(-hx * 0.7, 0, -hz * 0.58) * CFrame.Angles(0, math.rad(22), 0), 26, 14, 11, Color3.fromRGB(156, 134, 108), Enum.Material.WoodPlanks, Color3.fromRGB(108, 122, 134), Color3.fromRGB(255, 212, 134), false, anchorY)
		buildGableBuilding(mapModel, centre * CFrame.new(hx * 0.72, 0, -hz * 0.56) * CFrame.Angles(0, math.rad(-24), 0), 18, 12, 10, Color3.fromRGB(214, 226, 236), Enum.Material.WoodPlanks, Color3.fromRGB(64, 112, 148), Color3.fromRGB(180, 240, 255), false, anchorY)
		placeAnchoredShoreAsset("HalfSunkShrimpBoat", -hx * 1.24, -hz * 0.45, 40, 12, 1.4)
		placeAnchoredShoreAsset("BrokenCoastalPier", hx * 1.24, -hz * 0.28, -80, 0, 1.35)
		placeAnchoredShoreAsset("FloodedAirboatWreckDock", hx * 1.18, -hz * 0.65, -30, 0, 1.2)
	end

	-- 3. Winding Approach Gauntlet Causeway (dock landing pier -> stepped zig-zag boardwalk -> Boss Territory Gate)
	local dockZ = -hz - 72
	local dockCF = centre * CFrame.new(0, 0, dockZ)
	local dockCol = if id == "Cartzilla" or id == "BigRed" then Color3.fromRGB(122, 124, 128) else Color3.fromRGB(148, 108, 68)
	local dockMat = if id == "Cartzilla" or id == "BigRed" then Enum.Material.Concrete else Enum.Material.WoodPlanks
	local lanternCol = if id == "Keeper" then Color3.fromRGB(140, 235, 255) elseif id == "BigRed" then Color3.fromRGB(255, 96, 64) else Color3.fromRGB(255, 214, 138)
	-- Boat Landing Deck over water with seabed-anchored pilings (minY <= -42)
	local dockPilBotY = anchorY - 1
	mkPart(mapModel, "ApproachLandingDeck", Vector3.new(22, 2.2, 14), dockCF * CFrame.new(0, -1.1, 0), dockCol, dockMat, true)
	for _, px in { -9.5, 9.5 } do
		for _, pz in { -5.5, 5.5 } do
			local dockPilH = math.max(8, dockCF.Position.Y - dockPilBotY)
			mkPart(mapModel, "ApproachDockPiling", Vector3.new(1.8, dockPilH, 1.8), CFrame.new(dockCF.Position.X + px, dockPilBotY + dockPilH * 0.5, dockCF.Position.Z + pz), Color3.fromRGB(68, 56, 46), Enum.Material.Wood, true).Shape = Enum.PartType.Cylinder
		end
	end
	for _, bx in { -9.5, 9.5 } do
		mkPart(mapModel, "ApproachBollard", Vector3.new(1.8, 3.8, 1.8), dockCF * CFrame.new(bx, 1.9, -5.5), Color3.fromRGB(78, 64, 52), Enum.Material.Wood, true).Shape = Enum.PartType.Cylinder
	end
	-- Stepped winding segments leading from Landing Deck up to the Cave Mouth
	local waypoints = {
		Vector3.new(0, -0.4, dockZ + 14),
		Vector3.new(-10, 0.2, dockZ + 30),
		Vector3.new(8, 0.6, dockZ + 46),
		Vector3.new(0, 0.2, -hz * 0.92),
	}
	local prevPt = Vector3.new(0, -0.8, dockZ + 5)
	for wi, pt in waypoints do
		local segMid = (prevPt + pt) * 0.5
		local segLen = (pt - prevPt).Magnitude + 2.5
		local segCF = centre * CFrame.lookAt(prevPt, pt) * CFrame.new(0, 0, -segLen * 0.5 + 1.25)
		mkPart(mapModel, "ApproachCauseway", Vector3.new(11, 1.8, segLen), segCF, dockCol, dockMat, true)
		for _, rx in { -5.2, 5.2 } do
			local postCF = centre * CFrame.new(pt.X + rx, pt.Y, pt.Z)
			mkPart(mapModel, "ApproachRailPost", Vector3.new(0.9, 4.5, 0.9), postCF * CFrame.new(0, 2.25, 0), Color3.fromRGB(82, 68, 54), Enum.Material.Wood, true)
			local wp = postCF.Position
			local pilH = math.max(8, wp.Y - dockPilBotY)
			mkPart(mapModel, "ApproachCausewayPiling", Vector3.new(1.4, pilH, 1.4), CFrame.new(wp.X, dockPilBotY + pilH * 0.5, wp.Z), Color3.fromRGB(68, 56, 46), Enum.Material.Wood, true).Shape = Enum.PartType.Cylinder
			if wi % 2 == 1 or wi == #waypoints then
				local orb = mkPart(mapModel, "ApproachTorch", Vector3.new(1.4, 1.4, 1.4), postCF * CFrame.new(0, 4.9, 0), lanternCol, Enum.Material.Neon, false)
				orb.Shape = Enum.PartType.Ball
			end
		end
		-- Cover crate / barricade along the outer gauntlet edge (keeps center sprint lane clear!)
		local sideSign = if wi % 2 == 0 then 1 else -1
		mkPart(mapModel, "ApproachCover", Vector3.new(3.2, 2.4, 3.2), centre * CFrame.new(segMid.X + sideSign * 3.8, segMid.Y + 2.0, segMid.Z), Color3.fromRGB(142, 102, 62), Enum.Material.WoodPlanks, true)
		prevPt = pt
	end
	-- Open-water channel buoys, landing dock welcome arch & themed approach breadcrumbs
	LairDecor.DecorateApproach(mapModel, id, centre, half, seaY, anchorY, waypoints, dockZ)

	-- 4. Enclosed Sculpted Cave/Grotto Vault + Monumental Themed Portal + Underwater Reefs, Kelp & Coral!
	buildBossCaveCavern(mapModel, id, centre, half, seaY, false)
	BiomeWorld.PopulateSeabed(mapModel, centre, math.max(hx, hz) + 12, seaY, string.byte(id, 1) * 131)
	mapModel.Parent = lair
end

-- Underwater Hero Builders (directly from user's 10 underwater reference images + Nano Banana 3 sheets) ----

local function sculptSeabedPlateau(centerXZ: Vector3, rad: number, plateauY: number, seaY: number, matTop: Enum.Material, matSub: Enum.Material, seed: number)
	local seabedY = seaY - 46
	local minV = Vector3.new(centerXZ.X - rad - 12, seabedY - 4, centerXZ.Z - rad - 12)
	local maxV = Vector3.new(centerXZ.X + rad + 12, plateauY + 8, centerXZ.Z + rad + 12)
	local rgn = Region3.new(minV, maxV):ExpandToGrid(4)
	local mats, occs = Terrain:ReadVoxels(rgn, 4)
	local gSize = mats.Size
	local org = rgn.CFrame.Position - rgn.Size * 0.5
	for ix = 1, gSize.X do
		local wx = org.X + (ix - 0.5) * 4
		for iz = 1, gSize.Z do
			local wz = org.Z + (iz - 0.5) * 4
			local d = Vector2.new(wx - centerXZ.X, wz - centerXZ.Z).Magnitude
			if d <= rad + 8 then
				local fall = math.clamp(1.0 - (d / rad) ^ 1.5, 0, 1)
				local n = math.noise(wx * 0.035, wz * 0.035, seed) * 3.5
				local surfH = seabedY + (plateauY - seabedY) * fall + n * fall
				for iy = 1, gSize.Y do
					local wy = org.Y + (iy - 0.5) * 4
					if wy <= surfH + 1.0 then
						local occ = math.clamp((surfH + 1.5 - wy) / 4.0, 0.3, 1.0)
						if occ >= occs[ix][iy][iz] or mats[ix][iy][iz] == Enum.Material.Water or mats[ix][iy][iz] == Enum.Material.Air then
							occs[ix][iy][iz] = occ
							mats[ix][iy][iz] = if wy >= surfH - 3.5 then matTop else matSub
						end
					elseif wy <= seaY and mats[ix][iy][iz] ~= Enum.Material.Water then
						mats[ix][iy][iz] = Enum.Material.Water
						occs[ix][iy][iz] = 1.0
					end
				end
			end
		end
	end
	Terrain:WriteVoxels(rgn, 4, mats, occs)
	task.wait()
end

local function buildAtlantisDome(parent: Instance, cf: CFrame, domeScale: number, anchorY: number)
	-- Deep seabed basalt column extending all the way down to Y <= -42 so zero domes ever float on sloped cliffs!
	local colH = math.max(8, cf.Position.Y - anchorY + 2.5 * domeScale)
	local col = mkPart(parent, "AtlantisSeabedColumn", Vector3.new(colH, 28 * domeScale, 28 * domeScale), CFrame.new(cf.Position.X, anchorY - 1 + colH * 0.5, cf.Position.Z) * CFrame.Angles(0, 0, math.pi * 0.5), Color3.fromRGB(46, 54, 64), Enum.Material.Basalt, true)
	col.Shape = Enum.PartType.Cylinder

	-- Bright underwater turquoise crystal beacon lighting ALWAYS attached (both Blender PBR asset & fallback)
	local beacon = mkPart(parent, "AtlantisDomeBeacon", Vector3.new(3.2 * domeScale, 3.2 * domeScale, 3.2 * domeScale), cf * CFrame.new(0, 10.5 * domeScale, 0), Color3.fromRGB(115, 244, 255), Enum.Material.Neon, false)
	beacon.Shape = Enum.PartType.Ball
	local coreLight = Instance.new("PointLight")
	coreLight.Color = Color3.fromRGB(110, 238, 255)
	coreLight.Range = 95 * domeScale
	coreLight.Brightness = 3.2
	coreLight.Shadows = false
	coreLight.Parent = beacon

	-- Open-world explorable dome shell (CanCollide=false on mesh shell so players swim freely inside, solid basalt base below)
	if placeRSAsset(parent, "UnderwaterAtlantisDome", cf, domeScale, false) then
		return
	end
	local m = Instance.new("Model")
	m.Name = "AtlantisBioDome"
	local cliff = mkPart(m, "BasaltPedestal", Vector3.new(34, 8, 34) * domeScale, cf * CFrame.new(0, 4 * domeScale, 0), Color3.fromRGB(48, 56, 66), Enum.Material.Basalt, true)
	cliff.Shape = Enum.PartType.Cylinder
	cliff.Size = Vector3.new(8 * domeScale, 34 * domeScale, 34 * domeScale)
	cliff.CFrame = cf * CFrame.new(0, 4 * domeScale, 0) * CFrame.Angles(0, 0, math.pi * 0.5)

	local collar = mkPart(m, "DomeCollar", Vector3.new(2 * domeScale, 28 * domeScale, 28 * domeScale), cf * CFrame.new(0, 8.5 * domeScale, 0) * CFrame.Angles(0, 0, math.pi * 0.5), Color3.fromRGB(68, 92, 108), Enum.Material.Metal, true)
	collar.Shape = Enum.PartType.Cylinder

	local glass = mkPart(m, "GeodesicDomeGlass", Vector3.new(25 * domeScale, 24 * domeScale, 25 * domeScale), cf * CFrame.new(0, 9.2 * domeScale, 0), Color3.fromRGB(92, 224, 248), Enum.Material.Glass, false)
	glass.Shape = Enum.PartType.Ball
	glass.Transparency = 0.55

	local coreLight = Instance.new("PointLight")
	coreLight.Color = Color3.fromRGB(98, 232, 255)
	coreLight.Range = 60 * domeScale
	coreLight.Brightness = 2.6
	coreLight.Parent = glass

	-- Glowing interior city spires visible inside geodesic glass
	for _, sp in {
		{ 0, 0, 11, 3.4 }, { -4.5, 2.5, 8, 2.4 }, { 4.2, -2.8, 7.5, 2.2 }, { -2.8, -4.4, 6.2, 2.0 }, { 3.5, 3.8, 6.5, 2.0 },
	} do
		mkPart(m, "InnerCityTower", Vector3.new(sp[4], sp[3], sp[4]) * domeScale, cf * CFrame.new(sp[1] * domeScale, (9 + sp[3] * 0.5) * domeScale, sp[2] * domeScale), Color3.fromRGB(165, 244, 255), Enum.Material.Neon, false)
	end

	-- Pressurized cyan transit tube stub (open-world swim-through, 10x10 avatar-scaled)
	local tun = mkPart(m, "TransitTube", Vector3.new(16 * domeScale, 10, 10), cf * CFrame.new(16 * domeScale, 11 * domeScale, 0), Color3.fromRGB(80, 214, 242), Enum.Material.Glass, false)
	tun.Shape = Enum.PartType.Cylinder
	tun.Transparency = 0.35
	m.Parent = parent
end

local function buildAtlantisRuins(parent: Instance, cf: CFrame, s: number, anchorY: number)
	-- Deep stone foundation plinth extending down to Y <= -42
	local plinthH = math.max(6, cf.Position.Y - anchorY + 1.5 * s)
	mkPart(parent, "AtlantisRuinsFoundation", Vector3.new(30 * s, plinthH, 22 * s), CFrame.new(cf.Position.X, anchorY - 1 + plinthH * 0.5, cf.Position.Z) * cf.Rotation, Color3.fromRGB(98, 110, 102), Enum.Material.Cobblestone, true)

	-- Vivid underwater visibility lighting (amber braziers + glowing Atlantis crystal obelisk) ALWAYS spawned even when RS Asset loads!
	local centerCrystal = mkPart(parent, "AtlantisRuinsCrystal", Vector3.new(2.2 * s, 4.6 * s, 2.2 * s), cf * CFrame.new(0, 8.5 * s, 0), Color3.fromRGB(98, 240, 255), Enum.Material.Neon, false)
	local centerLight = Instance.new("PointLight")
	centerLight.Color = Color3.fromRGB(140, 242, 255)
	centerLight.Range = 75 * s
	centerLight.Brightness = 1.7
	centerLight.Shadows = false
	centerLight.Parent = centerCrystal
	for _, lx in { -11 * s, 11 * s } do
		local brazier = mkPart(parent, "RuinsBrazierOrb", Vector3.new(2.0 * s, 2.0 * s, 2.0 * s), cf * CFrame.new(lx, 5.2 * s, -10.5 * s), Color3.fromRGB(255, 204, 102), Enum.Material.Neon, false)
		brazier.Shape = Enum.PartType.Ball
		local bl = Instance.new("PointLight")
		bl.Color = Color3.fromRGB(255, 202, 110)
		bl.Range = 55 * s
		bl.Brightness = 1.5
		bl.Shadows = false
		bl.Parent = brazier
	end

	-- Open-world explorable ruins (CanCollide=false on mesh hull so players swim between pillars; solid AtlantisRuinsFoundation below)
	if placeRSAsset(parent, "UnderwaterAtlantisRuins", cf, s, false) then
		return
	end
	local m = Instance.new("Model")
	m.Name = "AncientAtlantisRuins"
	local stone = Color3.fromRGB(122, 138, 128)
	for ti, w in { 32, 28, 24 } do
		mkPart(m, "TempleTier", Vector3.new(w * s, 1.8 * s, 24 * s), cf * CFrame.new(0, (ti - 0.5) * 1.8 * s, 0), stone, Enum.Material.Cobblestone, true)
	end
	for si = 1, 5 do
		mkPart(m, "TempleStep", Vector3.new(16 * s, 0.9 * s, 2.2 * s), cf * CFrame.new(0, (si - 0.5) * 0.9 * s, (-13.5 + si * 1.6) * s), stone, Enum.Material.Slate, true)
	end
	for _, cx in { -11 * s, -5.5 * s, 5.5 * s, 11 * s } do
		for _, cz in { -7 * s, 6 * s } do
			local p = mkPart(m, "FlutedPillar", Vector3.new(2.0 * s, 14.5 * s, 2.0 * s), cf * CFrame.new(cx, 12.2 * s, cz), stone, Enum.Material.Concrete, true)
			p.Shape = Enum.PartType.Cylinder
			p.CFrame = cf * CFrame.new(cx, 12.2 * s, cz) * CFrame.Angles(0, 0, math.pi * 0.5)
			p.Size = Vector3.new(14.5 * s, 2.0 * s, 2.0 * s)
		end
	end
	mkPart(m, "PedimentLintel", Vector3.new(26 * s, 2.2 * s, 16 * s), cf * CFrame.new(0, 20.5 * s, -0.5 * s), stone, Enum.Material.Cobblestone, true)
	-- Warm amber glowing pedestal lanterns + crystal quartz clusters (Ref #7)
	for _, lx in { -9.5 * s, 9.5 * s } do
		mkPart(m, "LampPedestal", Vector3.new(2.2 * s, 4.0 * s, 2.2 * s), cf * CFrame.new(lx, 2.0 * s, -9.5 * s), stone, Enum.Material.Cobblestone, true)
		local orb = mkPart(m, "AmberLantern", Vector3.new(1.5 * s, 1.5 * s, 1.5 * s), cf * CFrame.new(lx, 4.6 * s, -9.5 * s), Color3.fromRGB(255, 196, 86), Enum.Material.Neon, false)
		orb.Shape = Enum.PartType.Ball
		local l = Instance.new("PointLight")
		l.Color = Color3.fromRGB(255, 196, 98)
		l.Range = 46 * s
		l.Brightness = 2.4
		l.Parent = orb
		for ci = 1, 3 do
			mkPart(m, "CrystalCluster", Vector3.new(1.0 * s, (2.2 + ci) * s, 1.0 * s), cf * CFrame.new(lx * 1.25 + (ci - 2) * 1.2 * s, 1.8 * s, -7 * s) * CFrame.Angles(ci * 0.25, ci * 0.6, (ci - 2) * 0.35), Color3.fromRGB(186, 240, 255), Enum.Material.Ice, false)
		end
	end
	m.Parent = parent
end

local function buildMonumentalRockArch(parent: Instance, cf: CFrame, s: number, anchorY: number)
	-- Anchor both stone arch feet firmly down to anchorY <= -42
	local footH = math.max(6, cf.Position.Y - anchorY + 4 * s)
	for _, sx in { -19 * s, 19 * s } do
		mkPart(parent, "ArchSeabedFoot", Vector3.new(10 * s, footH, 9 * s), cf * CFrame.new(sx, -footH * 0.5 + 3 * s, 0), Color3.fromRGB(66, 72, 64), Enum.Material.Rock, true)
	end
	-- Open-world swim-through sea arch (solid ArchSeabedFoot bases, CanCollide=false on mesh arch)
	if placeRSAsset(parent, "UnderwaterRockArch", cf, s, false) then
		return
	end
	local m = Instance.new("Model")
	m.Name = "MonumentalSeaArch"
	local nSeg = 11
	for i = 0, nSeg - 1 do
		local t = i / (nSeg - 1)
		local a = t * math.pi
		local px = math.cos(a) * 19 * s
		local py = math.sin(a) * 18 * s + 2 * s
		local rad = (5.4 - math.sin(a) * 1.8) * s
		local b = mkPart(m, "ArchRock", Vector3.new(rad * 1.8, rad * 1.5, rad * 1.4), cf * CFrame.new(px, py, (i % 2 - 0.5) * 1.2 * s) * CFrame.Angles(0, i * 0.2, a), Color3.fromRGB(72, 78, 70), Enum.Material.Rock, true)
		b.Shape = Enum.PartType.Ball
		if i == 2 or i == 8 or i == 5 then
			local shelfCol = if i == 5 then Color3.fromRGB(224, 92, 148) else Color3.fromRGB(240, 148, 72)
			mkPart(m, "ArchShelfCoral", Vector3.new(3.8 * s, 0.7 * s, 3.2 * s), cf * CFrame.new(px, py, -rad * 0.8), shelfCol, Enum.Material.SmoothPlastic, false)
		end
	end
	m.Parent = parent
end

local function buildSunkenChurch(parent: Instance, cf: CFrame, s: number, anchorY: number?)
	if anchorY then
		local footH = math.max(8, cf.Position.Y - anchorY + 2)
		mkPart(parent, "ChurchFoundation", Vector3.new(18 * s, footH, 26 * s), CFrame.new(cf.Position.X, anchorY - 1 + footH * 0.5, cf.Position.Z) * cf.Rotation, Color3.fromRGB(96, 104, 98), Enum.Material.Cobblestone, true)
	end
	-- Open-world explorable sunken church (solid ChurchFoundation below, CanCollide=false on mesh hull)
	if placeRSAsset(parent, "UnderwaterSunkenChurch", cf, s, false) then
		return
	end
	local m = Instance.new("Model")
	m.Name = "SunkenChurch"
	local st = Color3.fromRGB(132, 142, 134)
	mkPart(m, "Nave", Vector3.new(16 * s, 11 * s, 24 * s), cf * CFrame.new(0, 5.5 * s, 2 * s), st, Enum.Material.Cobblestone, true)
	mkPart(m, "SteepleTower", Vector3.new(8 * s, 21 * s, 8 * s), cf * CFrame.new(0, 10.5 * s, -9 * s), st, Enum.Material.Cobblestone, true)
	mkWedge(m, "SpireW1", Vector3.new(8 * s, 12 * s, 4 * s), cf * CFrame.new(0, 27 * s, -7 * s), Color3.fromRGB(74, 82, 78), Enum.Material.Slate, true)
	mkWedge(m, "SpireW2", Vector3.new(8 * s, 12 * s, 4 * s), cf * CFrame.new(0, 27 * s, -11 * s) * CFrame.Angles(0, math.pi, 0), Color3.fromRGB(74, 82, 78), Enum.Material.Slate, true)
	m.Parent = parent
end

local function buildSunkenSkyscraper(parent: Instance, cf: CFrame, h: number, w: number, anchorY: number)
	local footH = math.max(6, cf.Position.Y - anchorY + 2)
	mkPart(parent, "TowerSeabedFoot", Vector3.new(w + 2, footH, w + 2), CFrame.new(cf.Position.X, anchorY - 1 + footH * 0.5, cf.Position.Z) * cf.Rotation, Color3.fromRGB(70, 84, 80), Enum.Material.Concrete, true)
	-- Open-world explorable sunken tower (solid TowerSeabedFoot below, CanCollide=false on mesh hull)
	if placeRSAsset(parent, "UnderwaterSunkenTower", cf, h / 32, false) then
		return
	end
	local m = Instance.new("Model")
	m.Name = "SunkenSkyscraper"
	mkPart(m, "TowerCore", Vector3.new(w, h, w), cf * CFrame.new(0, h * 0.5, 0), Color3.fromRGB(84, 102, 98), Enum.Material.Concrete, true)
	mkPart(m, "GlassWindows", Vector3.new(w + 0.4, h * 0.85, w * 0.82), cf * CFrame.new(0, h * 0.48, 0), Color3.fromRGB(48, 96, 104), Enum.Material.Glass, false)
	mkPart(m, "SetbackTop", Vector3.new(w * 0.65, h * 0.3, w * 0.65), cf * CFrame.new(0, h * 1.12, 0), Color3.fromRGB(92, 108, 104), Enum.Material.Concrete, true)
	m.Parent = parent
end

local function buildSkybridge(parent: Instance, p1: Vector3, p2: Vector3, width: number, height: number)
	local dist = (p2 - p1).Magnitude
	if dist < 4 then
		return
	end
	local m = Instance.new("Model")
	m.Name = "Skybridge"
	local cf = CFrame.lookAt(p1, p2) * CFrame.new(0, 0, -dist * 0.5)
	local steel = Color3.fromRGB(64, 80, 88)
	mkPart(m, "BridgeDeck", Vector3.new(width, 0.85, dist), cf * CFrame.new(0, -height * 0.5, 0), steel, Enum.Material.Metal, true)
	mkPart(m, "BridgeRoof", Vector3.new(width, 0.7, dist), cf * CFrame.new(0, height * 0.5, 0), steel, Enum.Material.Metal, true)
	local glass = mkPart(m, "BridgeGlass", Vector3.new(width - 0.5, height - 0.9, dist - 0.4), cf, Color3.fromRGB(84, 198, 218), Enum.Material.Glass, false)
	glass.Transparency = 0.42
	local nRibs = math.max(2, math.floor(dist / 8))
	for ri = 0, nRibs do
		local zOff = -dist * 0.45 + (ri / nRibs) * (dist * 0.9)
		mkPart(m, "SteelRib", Vector3.new(width + 0.35, height + 0.2, 0.65), cf * CFrame.new(0, 0, zOff), steel, Enum.Material.Metal, false)
	end
	mkPart(m, "BridgeMoss", Vector3.new(width * 0.55, 0.45, dist * 0.42), cf * CFrame.new(0, height * 0.5 + 0.45, 0), Color3.fromRGB(68, 118, 72), Enum.Material.Grass, false)
	m.Parent = parent
end

local function buildSunkenCathedralSquare(parent: Instance, cf: CFrame, s: number, anchorY: number)
	local m = Instance.new("Model")
	m.Name = "SunkenCathedralSquare"
	local stone = Color3.fromRGB(134, 142, 132)
	local moss = Color3.fromRGB(68, 118, 72)
	-- Grounded stone plaza floor with deep foundation down to Y <= -42 (top flush at cf.Y + 0.6)
	local slabH = math.max(6, cf.Position.Y - anchorY + 1.5)
	mkPart(m, "PlazaFloor", Vector3.new(54 * s, slabH, 58 * s), cf * CFrame.new(0, 0.6 - slabH * 0.5, 0), stone, Enum.Material.Cobblestone, true)
	-- Perimeter colonnades (4 corner L-sections leaving wide cardinal entrances open)
	for _, sx in { -1, 1 } do
		for _, sz in { -1, 1 } do
			for ci = 0, 2 do
				local px = sx * (24 - ci * 5.5) * s
				local pz = sz * 26 * s
				local col = mkPart(m, "ColonnadePillar", Vector3.new(10 * s, 1.8 * s, 1.8 * s), cf * CFrame.new(px, 6.0 * s, pz) * CFrame.Angles(0, 0, math.pi * 0.5), stone, Enum.Material.Concrete, true)
				col.Shape = Enum.PartType.Cylinder
			end
			mkPart(m, "ColonnadeLintelX", Vector3.new(14 * s, 1.6 * s, 2.8 * s), cf * CFrame.new(sx * 18.5 * s, 11.6 * s, sz * 26 * s), stone, Enum.Material.Cobblestone, true)
			mkPart(m, "ColonnadeMossX", Vector3.new(10 * s, 0.55 * s, 2.0 * s), cf * CFrame.new(sx * 18.5 * s, 12.6 * s, sz * 26 * s), moss, Enum.Material.Grass, false)
			for ci = 1, 2 do
				local px = sx * 24 * s
				local pz = sz * (26 - ci * 5.5) * s
				local col = mkPart(m, "ColonnadePillarZ", Vector3.new(10 * s, 1.8 * s, 1.8 * s), cf * CFrame.new(px, 6.0 * s, pz) * CFrame.Angles(0, 0, math.pi * 0.5), stone, Enum.Material.Concrete, true)
				col.Shape = Enum.PartType.Cylinder
			end
			mkPart(m, "ColonnadeLintelZ", Vector3.new(2.8 * s, 1.6 * s, 14 * s), cf * CFrame.new(sx * 24 * s, 11.6 * s, sz * 19.5 * s), stone, Enum.Material.Cobblestone, true)
			-- Corner courtyard fountain basin
			local fx, fz = sx * 15 * s, sz * 18 * s
			local basin = mkPart(m, "PlazaFountain", Vector3.new(1.4 * s, 6.5 * s, 6.5 * s), cf * CFrame.new(fx, 1.5 * s, fz) * CFrame.Angles(0, 0, math.pi * 0.5), stone, Enum.Material.Cobblestone, true)
			basin.Shape = Enum.PartType.Cylinder
			local pool = mkPart(m, "FountainGlow", Vector3.new(0.4 * s, 5.2 * s, 5.2 * s), cf * CFrame.new(fx, 2.1 * s, fz) * CFrame.Angles(0, 0, math.pi * 0.5), Color3.fromRGB(92, 224, 240), Enum.Material.Neon, false)
			pool.Shape = Enum.PartType.Cylinder
		end
	end
	m.Parent = parent
end

local function buildStoneAqueduct(parent: Instance, p1: Vector3, p2: Vector3, deckY: number, groundY: number, width: number)
	local flat1 = Vector3.new(p1.X, deckY, p1.Z)
	local flat2 = Vector3.new(p2.X, deckY, p2.Z)
	local dist = (flat2 - flat1).Magnitude
	if dist < 24 then
		return
	end
	local m = Instance.new("Model")
	m.Name = "StoneAqueduct"
	local stone = Color3.fromRGB(124, 132, 122)
	local darkStone = Color3.fromRGB(92, 100, 92)
	local moss = Color3.fromRGB(66, 118, 70)
	local coralCols = { Color3.fromRGB(228, 96, 146), Color3.fromRGB(240, 152, 74) }
	local cf = CFrame.lookAt(flat1, flat2) * CFrame.new(0, 0, -dist * 0.5)

	local nArches = math.max(3, math.floor(dist / 22))
	local span = dist / nArches
	local pierH = math.max(8, (deckY - groundY) + 4)
	local pierMidY = groundY - 4 + pierH * 0.5 - deckY

	-- Top continuous stone water channel & parapets
	mkPart(m, "AqueductDeck", Vector3.new(width, 2.4, dist), cf, stone, Enum.Material.Cobblestone, true)
	for _, sx in { -1, 1 } do
		mkPart(m, "AqueductParapet", Vector3.new(1.1, 1.8, dist), cf * CFrame.new(sx * (width * 0.5 - 0.55), 1.9, 0), darkStone, Enum.Material.Cobblestone, true)
	end

	-- Grounded piers + curved stone arch ribs + moss/coral accents
	for i = 0, nArches do
		local zOff = -dist * 0.5 + i * span
		mkPart(m, "AqueductPier", Vector3.new(width + 0.6, pierH, 4.2), cf * CFrame.new(0, pierMidY, zOff), stone, Enum.Material.Cobblestone, true)
		mkPart(m, "ArchCapitalTrim", Vector3.new(width + 1.4, 1.4, 5.2), cf * CFrame.new(0, -1.5, zOff), darkStone, Enum.Material.Slate, true)
		if i % 2 == 0 then
			mkPart(m, "AqueductMossTop", Vector3.new(width * 0.7, 0.7, 8.5), cf * CFrame.new(0, 2.9, zOff), moss, Enum.Material.Grass, false)
			local coral = mkPart(m, "AqueductCoral", Vector3.new(2.2, 1.6, 2.2), cf * CFrame.new((i % 4 == 0 and 1 or -1) * (width * 0.45), 3.1, zOff), coralCols[(i % 2) + 1], Enum.Material.SmoothPlastic, false)
			coral.Shape = Enum.PartType.Ball
		end
		if i < nArches then
			local archMidZ = zOff + span * 0.5
			local archR = (span - 4.2) * 0.5
			for ai = 0, 4 do
				local a = (ai / 4) * math.pi
				local az = archMidZ - math.cos(a) * archR
				local ay = -1.6 - (1 - math.sin(a)) * (archR * 0.62)
				mkPart(m, "ArchSegment", Vector3.new(width - 0.4, 2.2, span * 0.24), cf * CFrame.new(0, ay, az) * CFrame.Angles(math.cos(a) * 0.65, 0, 0), darkStone, Enum.Material.Cobblestone, true)
			end
		end
	end
	m.Parent = parent
end

local function buildRustyCarWreck(parent: Instance, cf: CFrame, kind: number, scale: number, seed: number)
	local m = Instance.new("Model")
	m.Name = "RustyUnderwaterCar"
	local cols = {
		Color3.fromRGB(128, 64, 46),
		Color3.fromRGB(72, 92, 108),
		Color3.fromRGB(148, 114, 58),
		Color3.fromRGB(98, 108, 92),
	}
	local col = cols[seed % #cols + 1]
	local tilt = cf * CFrame.Angles(math.rad((seed % 7) - 3), 0, math.rad(((seed * 3) % 13) - 6))
	if kind == 1 then -- Compact Sedan
		mkPart(m, "Chassis", Vector3.new(5.4, 2.0, 10.6) * scale, tilt * CFrame.new(0, 1.5 * scale, 0), col, Enum.Material.CorrodedMetal, true)
		mkPart(m, "Cabin", Vector3.new(4.8, 1.8, 5.2) * scale, tilt * CFrame.new(0, 3.2 * scale, 0.5 * scale), col, Enum.Material.CorrodedMetal, true)
	elseif kind == 2 then -- Rusty Pickup Truck
		mkPart(m, "Chassis", Vector3.new(6.2, 2.3, 13.2) * scale, tilt * CFrame.new(0, 1.7 * scale, 0), col, Enum.Material.CorrodedMetal, true)
		mkPart(m, "Cab", Vector3.new(5.8, 2.4, 4.8) * scale, tilt * CFrame.new(0, 3.9 * scale, -1.6 * scale), col, Enum.Material.CorrodedMetal, true)
	elseif kind == 3 then -- Flooded Van
		mkPart(m, "VanBody", Vector3.new(6.4, 4.6, 14.0) * scale, tilt * CFrame.new(0, 2.8 * scale, 0), col, Enum.Material.CorrodedMetal, true)
	else -- Coastal SUV
		mkPart(m, "Chassis", Vector3.new(6.5, 2.4, 12.4) * scale, tilt * CFrame.new(0, 1.8 * scale, 0), col, Enum.Material.CorrodedMetal, true)
		mkPart(m, "Cabin", Vector3.new(6.0, 2.2, 7.4) * scale, tilt * CFrame.new(0, 3.9 * scale, 1.0 * scale), col, Enum.Material.CorrodedMetal, true)
	end
	for _, x in { -2.7, 2.7 } do
		for _, z in { -3.8, 3.8 } do
			local w = mkPart(m, "Wheel", Vector3.new(0.95, 2.0, 2.0) * scale, tilt * CFrame.new(x * scale, 0.9 * scale, z * scale) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(32, 34, 38), Enum.Material.SmoothPlastic, false)
			w.Shape = Enum.PartType.Cylinder
		end
	end
	m.Parent = parent
end

local builtUnderwater: { [string]: boolean } = {}
function BiomeWorld.BuildUnderwaterWorld(originXZ: Vector3, seaY: number)
	local key = string.format("%d,%d", math.floor(originXZ.X), math.floor(originXZ.Z))
	if builtUnderwater[key] then
		return
	end
	builtUnderwater[key] = true

	local root = workspace:FindFirstChild("UnderwaterBiomes")
	if not root then
		root = Instance.new("Folder")
		root.Name = "UnderwaterBiomes"
		root.Parent = workspace
	end
	local world = Instance.new("Model")
	world.Name = "UW_" .. key
	world.Parent = root

	local groundY = seabedFloorY(seaY)
	local anchorY = seabedAnchorY(seaY)

	-- 1. ATLANTIS BIO-DOME REEF CITY (pristine cliff-terraced glowing geodesic domes + transit tubes; SE open ocean pocket)
	local domeHub = originXZ + Places.Offset(155, 1620)
	sculptSeabedPlateau(domeHub, 92, seaY - 33, seaY, Enum.Material.Basalt, Enum.Material.Rock, 606)
	buildAtlantisDome(world, CFrame.new(domeHub.X, seaY - 34, domeHub.Z) * CFrame.Angles(0, math.rad(25), 0), 1.15, anchorY)
	local domeOffsets = {
		{ 46, -26, -34, 0.95, -40 },
		{ -42, 32, -37, 0.90, 110 },
		{ 34, 38, -35, 0.85, 15 },
		{ -48, -24, -36, 0.82, -85 },
	}
	local hubCenter = Vector3.new(domeHub.X, seaY - 23, domeHub.Z)
	for _, dSpec in domeOffsets do
		local dPos = Vector3.new(domeHub.X + dSpec[1], seaY + dSpec[3], domeHub.Z + dSpec[2])
		buildAtlantisDome(world, CFrame.new(dPos) * CFrame.Angles(0, math.rad(dSpec[5]), 0), dSpec[4], anchorY)
		local tubeEnd = dPos + Vector3.new(0, 10 * dSpec[4], 0)
		local tubeDist = (tubeEnd - hubCenter).Magnitude
		local tubeCF = CFrame.lookAt(hubCenter, tubeEnd) * CFrame.new(0, 0, -tubeDist * 0.5)
		local tube = mkPart(world, "BioDomeTubeLink", Vector3.new(10.0, 10.0, tubeDist), tubeCF, Color3.fromRGB(76, 212, 240), Enum.Material.Glass, false)
		tube.Transparency = 0.35
		-- Vertical basalt + cyan-ringed seabed support pylon beneath every transit tube down to Y <= -42
		local midTube = (hubCenter + tubeEnd) * 0.5
		local pylonH = math.max(8, midTube.Y - anchorY + 1)
		local pylon = mkPart(world, "AtlantisTubePylon", Vector3.new(pylonH, 3.6, 3.6), CFrame.new(midTube.X, anchorY - 1 + pylonH * 0.5, midTube.Z) * CFrame.Angles(0, 0, math.pi * 0.5), Color3.fromRGB(52, 68, 82), Enum.Material.Basalt, true)
		pylon.Shape = Enum.PartType.Cylinder
	end

	-- 2. ANCIENT SUNKEN ATLANTIS RUINS SANCTUARY (pristine colonnade temples, grand steps, amber lamps & crystals)
	local ruinsAt = originXZ + Places.Offset(163, 1980)
	sculptSeabedPlateau(ruinsAt, 86, seaY - 34, seaY, Enum.Material.Rock, Enum.Material.Cobblestone, 707)
	buildAtlantisRuins(world, CFrame.new(ruinsAt.X, seaY - 35, ruinsAt.Z) * CFrame.Angles(0, math.rad(15), 0), 1.25, anchorY)
	buildAtlantisRuins(world, CFrame.new(ruinsAt.X - 36, seaY - 37, ruinsAt.Z + 28) * CFrame.Angles(0, math.rad(-35), 0), 0.85, anchorY)

	-- 2b. OPEN-WORLD ATLANTIS PROMENADE CAUSEWAY (connects Bio-Domes <-> Ruins Sanctuary with lit seabed flagstones)
	local promStart = Vector3.new(domeHub.X, seaY - 35, domeHub.Z)
	local promEnd = Vector3.new(ruinsAt.X, seaY - 35, ruinsAt.Z)
	local promDelta = promEnd - promStart
	local promLen = promDelta.Magnitude
	local promSteps = math.max(4, math.floor(promLen / 48))
	for pi = 1, promSteps - 1 do
		local t = pi / promSteps
		local pt = promStart:Lerp(promEnd, t)
		local py = math.min(seaY - 20, terrainTopAt(pt.X, pt.Z, seaY - 35, seaY))
		local segCF = CFrame.lookAt(Vector3.new(pt.X, py, pt.Z), Vector3.new(promEnd.X, py, promEnd.Z))
		local slabH = math.max(6, py - anchorY + 1)
		mkPart(world, "AtlantisPromenadeSlab", Vector3.new(12, slabH, 32), CFrame.new(pt.X, anchorY - 1 + slabH * 0.5, pt.Z) * segCF.Rotation, Color3.fromRGB(108, 124, 118), Enum.Material.Cobblestone, true)
		local pOrb = mkPart(world, "AtlantisPromenadeBeacon", Vector3.new(1.6, 1.6, 1.6), segCF * CFrame.new(5.2, 2.2, 0), Color3.fromRGB(115, 244, 255), Enum.Material.Neon, false)
		pOrb.Shape = Enum.PartType.Ball
	end

	-- 3. MONUMENTAL CORAL-ENCRUSTED SEA ARCHES (only in deep open water >= 32 studs below seaY so zero arch tops pierce air!)
	for _, spec in { { 48, 420, 1.2, 30 }, { 210, 440, 1.1, -45 }, { 330, 460, 1.0, 80 } } do
		for push = 0, 3 do
			local archAt = originXZ + Places.Offset(spec[1], spec[2] + push * 180)
			if isClearDeepWater(archAt.X, archAt.Z, 26, seaY, 32) then
				sculptSeabedPlateau(archAt, 44, groundY + 1, seaY, Enum.Material.Rock, Enum.Material.Sand, spec[1])
				local ay = math.min(seaY - 32, terrainTopAt(archAt.X, archAt.Z, groundY, seaY))
				buildMonumentalRockArch(world, CFrame.new(archAt.X, ay, archAt.Z) * CFrame.Angles(0, math.rad(spec[4]), 0), spec[3], anchorY)
				break
			end
		end
	end

	-- 4. SUNKEN CATHEDRAL SQUARE & WRECKED COASTAL TOWN (strictly submerged deep-water check so zero sunken props sit on dry land!)
	local townAt = originXZ + Places.Offset(150, 560)
	local townFloorY = underwaterFloorAt(townAt.X, townAt.Z, seaY, 26) or groundY
	buildSunkenCathedralSquare(world, CFrame.new(townAt.X, townFloorY, townAt.Z) * CFrame.Angles(0, math.rad(-20), 0), 1.0, anchorY)
	buildSunkenChurch(world, CFrame.new(townAt.X, townFloorY + 0.5, townAt.Z) * CFrame.Angles(0, math.rad(-20), 0), 1.05, anchorY)
	for ti = 1, 10 do
		local ang = ti * (math.pi * 2 / 10)
		local rad = 46 + (ti % 3) * 24
		local hx = townAt.X + math.cos(ang) * rad
		local hz = townAt.Z + math.sin(ang) * rad
		local hy = underwaterFloorAt(hx, hz, seaY, 18)
		if hy then
			local wreckTilt = CFrame.Angles(math.rad((ti % 5 - 2) * 3.5), ang + math.pi * 0.5, math.rad((ti % 4 - 1.5) * 4.5))
			buildGableBuilding(world, CFrame.new(hx, hy - 0.5, hz) * wreckTilt, 18 + (ti % 3) * 4, 13 + (ti % 2) * 3, 10 + (ti % 3) * 2, Color3.fromRGB(154, 168, 158), Enum.Material.WoodPlanks, Color3.fromRGB(82, 92, 86), Color3.fromRGB(140, 224, 210), false, anchorY)
		end
		local cx = townAt.X + math.cos(ang + 0.25) * (rad - 12)
		local cz = townAt.Z + math.sin(ang + 0.25) * (rad - 12)
		local cy = underwaterFloorAt(cx, cz, seaY, 14)
		if cy then
			buildRustyCarWreck(world, CFrame.new(cx, cy, cz) * CFrame.Angles(0, ang * 1.3, 0), (ti % 4) + 1, 0.85 + (ti % 3) * 0.2, ti * 13)
		end
		if ti % 3 == 0 and hy and hy <= seaY - 18 then
			placeRSAsset(world, "HalfSunkShrimpBoat", CFrame.new(hx + 16, hy + 1.5, hz - 12) * CFrame.Angles(math.rad(14), ang, math.rad(-18)), 1.2, true)
		end
	end

	-- 5. DEEP SUNKEN METROPOLIS SKYLINE (tilted high-rises + elevated glass/steel skybridges + wrecked street vehicles)
	local metroAt = originXZ + Places.Offset(285, 1680)
	sculptSeabedPlateau(metroAt, 115, groundY + 1, seaY, Enum.Material.Slate, Enum.Material.Rock, 1010)
	local metroTowers = {
		{ 0, 0, 38, 18 }, { -34, 22, 30, 14 }, { 30, -26, 36, 16 }, { -26, -30, 26, 13 },
		{ 36, 28, 28, 14 }, { 54, -8, 24, 12 }, { -52, 6, 28, 14 }, { 8, 48, 32, 15 },
	}
	for mi, sp in metroTowers do
		local tx, tz = metroAt.X + sp[1], metroAt.Z + sp[2]
		local ty = underwaterFloorAt(tx, tz, seaY, 28) or groundY
		local maxH = math.min(sp[3], ((seaY - 4) - ty) / 1.30)
		local towerTilt = CFrame.Angles(math.rad((mi % 3 - 1) * 3.5), math.rad(mi * 18), math.rad(((mi + 1) % 3 - 1) * 3.0))
		buildSunkenSkyscraper(world, CFrame.new(tx, ty, tz) * towerTilt, maxH, sp[4], anchorY)
		local vx, vz = metroAt.X + sp[1] * 0.6 + 10, metroAt.Z + sp[2] * 0.6 - 8
		local vy = underwaterFloorAt(vx, vz, seaY, 14)
		if vy then
			buildRustyCarWreck(world, CFrame.new(vx, vy, vz) * CFrame.Angles(0, mi * 0.9, 0), ((mi + 1) % 4) + 1, 0.85 + (mi % 4) * 0.16, mi * 29)
		end
	end
	for _, pair in { { 1, 2 }, { 1, 3 }, { 1, 4 }, { 1, 5 }, { 2, 7 }, { 2, 8 }, { 3, 6 }, { 5, 8 } } do
		local a, b = metroTowers[pair[1]], metroTowers[pair[2]]
		local minH = math.min(a[3], b[3])
		local bridgeY = groundY + minH * 0.68
		buildSkybridge(
			world,
			Vector3.new(metroAt.X + a[1], bridgeY, metroAt.Z + a[2]),
			Vector3.new(metroAt.X + b[1], bridgeY, metroAt.Z + b[2]),
			4.6,
			4.2
		)
		if minH >= 30 then
			local lowY = groundY + minH * 0.42
			buildSkybridge(
				world,
				Vector3.new(metroAt.X + a[1], lowY, metroAt.Z + a[2]),
				Vector3.new(metroAt.X + b[1], lowY, metroAt.Z + b[2]),
				4.2,
				3.8
			)
		end
	end

	-- 5b. MOSSY STONE AQUEDUCT ARCHES (linking Atlantis Bio-Domes <-> Sunken Atlantis Ruins cleanly with piers down to anchorY <= -42)
	local toRuinsVec = Vector3.new(ruinsAt.X - domeHub.X, 0, ruinsAt.Z - domeHub.Z)
	local toRuinsDir = if toRuinsVec.Magnitude > 1 then toRuinsVec.Unit else Vector3.new(0, 0, 1)
	local domeEdge = Vector3.new(domeHub.X, groundY, domeHub.Z) + toRuinsDir * 96
	local ruinsEdge = Vector3.new(ruinsAt.X, groundY, ruinsAt.Z) - toRuinsDir * 72
	buildStoneAqueduct(world, domeEdge, ruinsEdge, seaY - 19, anchorY, 7.5)

	local domeSideDir = Vector3.new(-toRuinsDir.Z, 0, toRuinsDir.X)
	local domeFlankStart = Vector3.new(domeHub.X, groundY, domeHub.Z) + domeSideDir * 92 - toRuinsDir * 35
	buildStoneAqueduct(world, domeFlankStart, domeFlankStart + toRuinsDir * 135, seaY - 21, anchorY, 7.0)

	-- 6..10. DENSE GOLDEN KELP GROVES, CORAL GARDENS, WRECKED CARS & RUINED HOMES ON DEEP SEABED ONLY!
	local rng = Random.new(math.floor(originXZ.X * 17 + originXZ.Z * 31))
	for zi = 1, 28 do
		local a = (zi / 28) * math.pi * 2
		local dist = 145 + (zi % 5) * 78
		local px = originXZ.X + math.cos(a) * dist
		local pz = originXZ.Z + math.sin(a) * dist
		local py = underwaterFloorAt(px, pz, seaY, 16)
		if not py then
			continue
		end
		local p = Vector3.new(px, py, pz)
		if zi % 4 == 0 then
			local hx, hz = px + 12, pz - 10
			local hy = underwaterFloorAt(hx, hz, seaY, 18)
			if hy then
				buildGableBuilding(world, CFrame.new(hx, hy - 0.5, hz) * CFrame.Angles(math.rad(5), a, math.rad(-6)), 16, 12, 9, Color3.fromRGB(142, 156, 148), Enum.Material.WoodPlanks, Color3.fromRGB(78, 86, 82), Color3.fromRGB(130, 215, 200), false, anchorY)
			end
		end
		if zi % 2 == 0 then
			local cx, cz = px - 10, pz + 8
			local cy = underwaterFloorAt(cx, cz, seaY, 14)
			if cy then
				buildRustyCarWreck(world, CFrame.new(cx, cy, cz) * CFrame.Angles(0, a * 1.7, 0), (zi % 4) + 1, rng:NextNumber(0.85, 1.15), zi * 19)
			end
		end
		local headroom = (seaY - 3.5) - py
		if headroom >= 14 then
			local kScale = math.clamp(headroom / 23.0, 0.55, 1.4)
			if not placeRSAsset(world, "UnderwaterGoldenKelp", CFrame.new(p - Vector3.new(0, 0.3, 0)) * CFrame.Angles(0, a, 0), rng:NextNumber(0.65 * kScale, kScale), false) then
				for k = 1, 4 do
					local kh = math.min(rng:NextNumber(16, 26), headroom - 1)
					mkPart(world, "GiantGoldenKelp", Vector3.new(1.6, kh, 0.4), CFrame.new(p + Vector3.new(k * 2.5 - 5, kh * 0.48, (k % 2) * 2)) * CFrame.Angles(0.1, k, -0.1), Color3.fromRGB(208, 162, 42), Enum.Material.Grass, false)
				end
			end
		end
		local corX, corZ = px + 8, pz - 6
		local corY = underwaterFloorAt(corX, corZ, seaY, 14)
		if corY then
			local corScale = math.clamp(((seaY - 3.5) - corY) / 5.0, 0.85, 1.55)
			placeRSAsset(world, "UnderwaterCoralCluster", CFrame.new(Vector3.new(corX, corY - 0.3, corZ)) * CFrame.Angles(0, rng:NextNumber(0, 6.28), 0), rng:NextNumber(0.95, corScale), false)
		end
	end

	-- 7. COMPACT OPEN-SPACE HORIZON LANDMARKS & 4-QUADRANT CHANNEL BUOYS (fill empty ocean gaps, anchored <= -42)
	local hzRoot = workspace:FindFirstChild("HorizonLandmarks")
	if not hzRoot then
		hzRoot = Instance.new("Folder")
		hzRoot.Name = "HorizonLandmarks"
		hzRoot.Parent = workspace
	end
	local hzKey = `HZ_{math.round(originXZ.X)},{math.round(originXZ.Z)}`
	local oldHz = hzRoot:FindFirstChild(hzKey)
	if oldHz then
		oldHz:Destroy()
	end
	local hzModel = Instance.new("Model")
	hzModel.Name = hzKey
	hzModel.Parent = hzRoot
	local function hzPart(name: string, size: Vector3, cf: CFrame, col: Color3, mat: Enum.Material, collide: boolean, shape: Enum.PartType?): Part
		local p = mkPart(hzModel, name, size, cf, col, mat, collide)
		p.CanQuery = collide
		p.CanTouch = false
		p.CastShadow = false
		if shape then
			p.Shape = shape
		end
		return p
	end

	-- Three compact open-space landmarks in empty water gaps around originXZ
	local gapSpecs = {
		{ deg = 65, dist = 760, kind = "FerryPier" },
		{ deg = 235, dist = 820, kind = "WatchtowerIslet" },
		{ deg = 315, dist = 690, kind = "BaitShackShoal" },
	}
	for _, gs in gapSpecs do
		local placedGap = false
		for push = 0, 3 do
			local pt = originXZ + Places.Offset(gs.deg, gs.dist + push * 140)
			if isClearDeepWater(pt.X, pt.Z, 28, seaY, 16) then
				local cf0 = CFrame.new(pt.X, seaY, pt.Z) * CFrame.Angles(0, math.rad(gs.deg), 0)
				local pilBot = anchorY - 1
				local pilTop = seaY + 2.5
				local pilH = math.max(10, pilTop - pilBot)
				if gs.kind == "FerryPier" then
					hzPart("SunkenFerryDeck", Vector3.new(24, 2.2, 42), cf0 * CFrame.new(0, 1.8, 0) * CFrame.Angles(math.rad(4), 0, 0), Color3.fromRGB(122, 108, 86), Enum.Material.WoodPlanks, true)
					for _, px in { -9, 9 } do
						for _, pz in { -14, 0, 14 } do
							hzPart("FerryPierPiling", Vector3.new(2.2, pilH, 2.2), cf0 * CFrame.new(px, pilBot - seaY + pilH * 0.5, pz), Color3.fromRGB(78, 66, 52), Enum.Material.Wood, true, Enum.PartType.Cylinder)
						end
					end
					hzPart("FerryBillboardPost", Vector3.new(1.8, 18, 1.8), cf0 * CFrame.new(0, 11, -12), Color3.fromRGB(82, 86, 92), Enum.Material.Metal, false)
					hzPart("FerryBillboard", Vector3.new(20, 9, 1.2), cf0 * CFrame.new(0, 17, -12) * CFrame.Angles(0, 0, math.rad(-4)), Color3.fromRGB(224, 178, 72), Enum.Material.SmoothPlastic, false)
				elseif gs.kind == "WatchtowerIslet" then
					local sandH = 51
					hzPart("WatchtowerShoalBase", Vector3.new(44, sandH, 44), cf0 * CFrame.new(0, pilBot - seaY + sandH * 0.5, 0), Color3.fromRGB(214, 194, 144), Enum.Material.Sand, true, Enum.PartType.Cylinder)
					hzPart("WatchtowerLegs", Vector3.new(12, 18, 12), cf0 * CFrame.new(0, 10, 0), Color3.fromRGB(114, 84, 54), Enum.Material.WoodPlanks, false)
					hzPart("WatchtowerCab", Vector3.new(14, 8, 14), cf0 * CFrame.new(0, 22, 0), Color3.fromRGB(168, 138, 96), Enum.Material.WoodPlanks, false)
					hzPart("WatchtowerRoof", Vector3.new(16, 4.5, 16), cf0 * CFrame.new(0, 28, 0), Color3.fromRGB(58, 122, 136), Enum.Material.Metal, false)
					hzPart("WatchtowerBeacon", Vector3.new(2.4, 2.4, 2.4), cf0 * CFrame.new(0, 23, 0), Color3.fromRGB(255, 224, 132), Enum.Material.Neon, false, Enum.PartType.Ball)
				else
					local shoalH = 49
					hzPart("BaitShackShoalBase", Vector3.new(38, shoalH, 38), cf0 * CFrame.new(0, pilBot - seaY + shoalH * 0.5, 0), Color3.fromRGB(204, 184, 136), Enum.Material.Sand, true, Enum.PartType.Cylinder)
					hzPart("BaitShackWall", Vector3.new(16, 10, 14), cf0 * CFrame.new(0, 6.5, 0), Color3.fromRGB(148, 168, 158), Enum.Material.WoodPlanks, false)
					hzPart("BaitShackRoof", Vector3.new(18, 3.5, 16), cf0 * CFrame.new(0, 13, 0) * CFrame.Angles(0, 0, math.rad(5)), Color3.fromRGB(132, 68, 58), Enum.Material.CorrodedMetal, false)
					hzPart("BaitShackLantern", Vector3.new(2.0, 2.0, 2.0), cf0 * CFrame.new(0, 9.5, -8), Color3.fromRGB(255, 210, 120), Enum.Material.Neon, false, Enum.PartType.Ball)
				end
				placedGap = true
				break
			end
		end
	end

	-- 4-quadrant Channel Buoys along N/E/S/W open sightlines
	for bi, deg in { 0, 90, 180, 270, 45, 135, 225, 315 } do
		local bPt = originXZ + Places.Offset(deg, 460 + (bi % 2) * 180)
		if isClearDeepWater(bPt.X, bPt.Z, 12, seaY, 14) then
			local bCF = CFrame.new(bPt.X, seaY, bPt.Z)
			local bBot = anchorY - 1
			local bH = math.max(10, seaY - bBot)
			hzPart("ChannelBuoyPiling", Vector3.new(2.8, bH, 2.8), CFrame.new(bPt.X, bBot + bH * 0.5, bPt.Z), Color3.fromRGB(72, 78, 82), Enum.Material.Metal, false, Enum.PartType.Cylinder)
			local col = if bi % 2 == 0 then Color3.fromRGB(214, 62, 52) else Color3.fromRGB(56, 174, 98)
			hzPart("ChannelBuoyFloat", Vector3.new(6.2, 5.2, 6.2), bCF * CFrame.new(0, 1.8, 0), col, Enum.Material.Metal, false, Enum.PartType.Cylinder)
			hzPart("ChannelBuoyTower", Vector3.new(2.0, 9.0, 2.0), bCF * CFrame.new(0, 8.6, 0), col, Enum.Material.Metal, false)
			hzPart("ChannelBuoyLight", Vector3.new(1.8, 1.8, 1.8), bCF * CFrame.new(0, 13.8, 0), Color3.fromRGB(255, 228, 118), Enum.Material.Neon, false, Enum.PartType.Ball)
		end
	end
end

return BiomeWorld
