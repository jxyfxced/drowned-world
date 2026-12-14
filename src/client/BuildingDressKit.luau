--!strict
-- Building detail kit (brother A 2026-12-12: "can we make buildings look less plain"). Fits a set of small display
-- pieces onto one building's real faces: window frames (some boarded, some broken dark, two that glow warm at night),
-- window awnings, a door frame, roof trim, a dark waterline and a lighter flood mark, moss / rust near the water,
-- roof clutter (AC units, a water tank, a dish, an antenna, solar panels, a laundry rack, a tarp) and now and then a
-- tire, driftwood or a laundry line to the next building. Nothing collides, nothing can be hit or raycast (prompts,
-- taps and aim pass through), no text. Every spot is found by raycasting the building itself, so pieces sit on real
-- walls and flat roofs, never in the air. Same look for everyone: the random seed is the building's position.
-- Pieces come from a pool (Parts with a SpecialMesh for the Studio AI meshes, plain blocks / wedges for the rest).
-- The driver (BuildingDress.client) decides which buildings are near enough; settings: Config.BUILDING_DRESS.

local Kit = {}

export type Building = {
	inst: Instance,
	cf: CFrame, -- the building's box (upright)
	size: Vector3,
	style: string, -- House / Shop / Motel / Tall / Shack
	seed: number,
	loot: boolean, -- a break-in building (PlacesView moves / tints it): no wall materials
	street: Vector3?, -- flat direction of the street side (doors and awnings face it)
	pieces: { BasePart }, -- what is drawn now (empty when not dressed)
	panes: { BasePart }, -- warm windows (part of pieces)
	bars: { BasePart }, -- their cross bars (shown with them)
	lit: number, -- 0 dark, 1 glowing, 2 glowing + light
	dressed: boolean,
	varied: boolean, -- wall materials applied once
}

type Face = { n: Vector3, t: Vector3, half: number, width: number } -- world normal, world along-wall axis

local D: any = nil
local seaY = 0
local folder: Folder? = nil
local pools: { [string]: { BasePart } } = {}
local keepOut: { Vector3 } = {}
local meshCount = 0 -- Studio AI mesh pieces drawn now (all buildings)
local meshCap = math.huge

-- Most mesh pieces drawn at once (the driver sets it; LiteMode halves it). Over the cap a window is plain wall.
function Kit.SetMeshCap(n: number)
	meshCap = n
end

function Kit.Setup(settings: any, sea: number, parent: Folder)
	D = settings
	seaY = sea
	folder = parent
end

-- Deterministic seed from a position (same on every client).
function Kit.SeedOf(p: Vector3): number
	local x, y, z = math.floor(p.X + 0.5), math.floor(p.Y + 0.5), math.floor(p.Z + 0.5)
	return (x * 73856093 + y * 19349663 + z * 83492791) % 2147483647
end

-- Style from a name (Config Names), nil when the name says it is not a building or says nothing.
function Kit.StyleOfName(name: string): (string?, boolean)
	local low = string.lower(name)
	for _, w in D.Skip :: { string } do
		if string.find(low, string.lower(w), 1, true) then
			return nil, true
		end
	end
	for _, pair in D.Names :: { { string } } do
		if string.find(low, string.lower(pair[1]), 1, true) then
			return pair[2], false
		end
	end
	return nil, false
end

local function boxOf(inst: Instance): (CFrame?, Vector3?)
	if inst:IsA("Model") then
		local cf, size = inst:GetBoundingBox()
		return cf, size
	elseif inst:IsA("BasePart") then
		return inst.CFrame, inst.Size
	end
	return nil, nil
end

-- A Building record for this instance, or nil when it is too small, tilted or under the sea.
function Kit.Make(inst: Instance, style: string, loot: boolean, street: Vector3?): Building?
	local cf, size = boxOf(inst)
	if not cf or not size then
		return nil
	end
	if math.abs(cf.UpVector.Y) < 0.95 then
		return nil
	end
	-- Make the box's up axis world-up (a box turned upside down still works).
	if cf.UpVector.Y < 0 then
		cf = cf * CFrame.Angles(math.pi, 0, 0)
	end
	local top = cf.Y + size.Y / 2
	if size.X < D.MinSize or size.Z < D.MinSize or top < seaY + D.MinSize then
		return nil
	end
	return {
		inst = inst,
		cf = cf,
		size = size,
		style = style,
		seed = Kit.SeedOf(cf.Position),
		loot = loot,
		street = street,
		pieces = {},
		panes = {},
		bars = {},
		lit = 0,
		dressed = false,
		varied = false,
	}
end

-- Flat distance from a point to the building's box (0 inside).
function Kit.Distance(b: Building, p: Vector3): number
	local l = b.cf:PointToObjectSpace(p)
	local dx = math.max(math.abs(l.X) - b.size.X / 2, 0)
	local dz = math.max(math.abs(l.Z) - b.size.Z / 2, 0)
	return math.sqrt(dx * dx + dz * dz)
end

-- Pool ----------------------------------------------------------------------------------------------------------
local function quiet(p: BasePart)
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Locked = true
end

local function take(kind: string): BasePart
	local list = pools[kind]
	if list and #list > 0 then
		return table.remove(list) :: BasePart
	end
	local real = game:GetService("ReplicatedStorage"):FindFirstChild("DressPbr")
	local tpl = real and real:FindFirstChild(kind)
	if tpl and tpl:IsA("MeshPart") then -- the real PBR look (HeldPbr.DressKit); Size scales the mesh itself
		local mp = tpl:Clone()
		quiet(mp)
		mp:SetAttribute("DressKind", kind)
		return mp
	end
	local p: BasePart
	if kind == "Wedge" then
		p = Instance.new("WedgePart")
	else
		p = Instance.new("Part")
	end
	quiet(p)
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	local m = D.Meshes[kind]
	if m then
		p.Transparency = 0
		p.Size = Vector3.one
		local sm = Instance.new("SpecialMesh")
		sm.MeshType = Enum.MeshType.FileMesh
		sm.MeshId = m.Mesh
		sm.TextureId = m.Texture
		sm.Parent = p
	end
	p:SetAttribute("DressKind", kind)
	return p
end

local function give(p: BasePart)
	local kind = p:GetAttribute("DressKind")
	if typeof(kind) ~= "string" then
		p:Destroy()
		return
	end
	local light = p:FindFirstChildWhichIsA("PointLight")
	if light then
		light:Destroy()
	end
	if D.Meshes[kind] then
		meshCount -= 1
	end
	p.Parent = nil
	local list = pools[kind]
	if not list then
		list = {}
		pools[kind] = list
	end
	table.insert(list, p)
end

-- Placing ------------------------------------------------------------------------------------------------------
type Ctx = { b: Building, rng: Random, params: RaycastParams, budget: number }

local function room(ctx: Ctx): boolean
	return #ctx.b.pieces < ctx.budget
end

local function put(ctx: Ctx, p: BasePart)
	p.Parent = folder
	table.insert(ctx.b.pieces, p)
end

local function block(ctx: Ctx, size: Vector3, cf: CFrame, color: Color3, material: Enum.Material?, wedge: boolean?): BasePart?
	if not room(ctx) then
		return nil
	end
	local p = take(if wedge then "Wedge" else "Block")
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = material or Enum.Material.SmoothPlastic
	p.Transparency = 0
	p.Reflectance = 0
	put(ctx, p)
	return p
end

local function mesh(ctx: Ctx, kind: string, cf: CFrame, scale: number?): BasePart?
	if not room(ctx) or meshCount >= meshCap then
		return nil
	end
	local m = D.Meshes[kind]
	local p = take(kind)
	meshCount += 1
	local sm = p:FindFirstChildWhichIsA("SpecialMesh")
	if sm then
		sm.Scale = (m.Size / m.Native) * (scale or 1)
	end
	p.Size = m.Size * (scale or 1)
	p.CFrame = cf
	put(ctx, p)
	return p
end

local function clearOfPrompts(at: Vector3): boolean
	for _, k in keepOut do
		if (k - at).Magnitude < D.PromptClear then
			return false
		end
	end
	return true
end

local function faces(b: Building): { Face }
	local list: { Face } = {}
	local cf, s = b.cf, b.size
	table.insert(list, { n = cf.RightVector, t = -cf.LookVector, half = s.X / 2, width = s.Z })
	table.insert(list, { n = -cf.RightVector, t = cf.LookVector, half = s.X / 2, width = s.Z })
	table.insert(list, { n = -cf.LookVector, t = -cf.RightVector, half = s.Z / 2, width = s.X })
	table.insert(list, { n = cf.LookVector, t = cf.RightVector, half = s.Z / 2, width = s.X })
	return list
end

-- The wall at (u along the face, world height y): hit point when the wall there is upright, solid and not a tiny
-- part, else nil. flush = the wall is the box face itself (within 1.5 studs).
local function wallAt(ctx: Ctx, f: Face, u: number, y: number): (Vector3?, boolean, BasePart?)
	local c = ctx.b.cf.Position
	local origin = Vector3.new(c.X, y, c.Z) + f.n * (f.half + 3) + f.t * u
	local r = workspace:Raycast(origin, -f.n * (f.half * 2 + 3), ctx.params)
	if not r then
		return nil, false, nil
	end
	local part = r.Instance
	if not part:IsA("BasePart") or r.Normal:Dot(f.n) < 0.9 or part.Transparency > 0.4 then
		return nil, false, nil
	end
	local big = math.max(part.Size.X, part.Size.Y, part.Size.Z)
	-- Deeper than 6 studs into the box is an inside wall seen through an open front (a carport, a glass shop front):
	-- nothing goes there.
	if big < 4 or part.Material == Enum.Material.Glass or r.Distance > 9 then
		return nil, false, nil
	end
	return r.Position, (r.Distance <= 4.5), part
end

local function faceCF(at: Vector3, n: Vector3): CFrame
	-- -Z (front) points out of the wall, Y up
	return CFrame.lookAt(at, at + n)
end

local wallsHit: { [BasePart]: boolean } = {}

-- Break-in buildings (PlacesView) shake and get a see-through hole cut at the breaker's height, from the water or the
-- ground floor up to ~8.5 studs: nothing is drawn on their walls in that band, so no piece floats in front of a hole.
local function breakInBand(b: Building, y: number): boolean
	return b.loot and y < math.max(seaY, b.cf.Y - b.size.Y / 2) + D.BreakInClear
end

-- A band along a whole face at height y (only where the wall is flush at both ends and the middle).
local function band(ctx: Ctx, f: Face, y: number, h: number, depth: number, color: Color3, material: Enum.Material?)
	if breakInBand(ctx.b, y) then
		return
	end
	local w = f.width - 0.6
	local a, fa, pa = wallAt(ctx, f, 0, y)
	local l, fl = wallAt(ctx, f, -w / 2 + 0.3, y)
	local r, fr = wallAt(ctx, f, w / 2 - 0.3, y)
	if not a or not l or not r or not pa or not (fa and fl and fr) then
		return
	end
	if math.abs((l - r):Dot(f.n)) > 0.3 then
		return
	end
	wallsHit[pa] = true
	block(ctx, Vector3.new(w, h, depth), faceCF(a + f.n * (depth / 2), f.n), color, material)
end

local function pick<T>(rng: Random, list: { T }): T
	return list[rng:NextInteger(1, #list)]
end

-- Windows, warm panes, broken holes, boarded planks, window awnings on one face.
local function windows(ctx: Ctx, f: Face, bottom: number, top: number, doorU: number?, street: boolean)
	local b, rng = ctx.b, ctx.rng
	local W: Vector3 = D.Window
	local cols = math.max(1, math.floor((f.width - 3) / D.WindowSpacing))
	local step = f.width / (cols + 1)
	local rows: { number } = {}
	local k = 0
	while true do
		local y = bottom + D.FloorHeight * k + 4.2
		if y + W.Y / 2 > top - 0.6 then
			break
		end
		if y - W.Y / 2 > seaY + 0.8 and not breakInBand(b, y - W.Y / 2) then
			table.insert(rows, y)
		end
		k += 1
		if k > 12 then
			break
		end
	end
	if #rows == 0 and top - (seaY + 0.8) > W.Y + 2 then
		local y = (math.max(seaY + 0.8, bottom) + top) / 2
		if not breakInBand(b, y - W.Y / 2) then
			table.insert(rows, y)
		end
	end
	local odds = D.WindowOdds
	local awnings = 0
	for ri, y in rows do
		for ci = 1, cols do
			if not room(ctx) then
				return
			end
			local u = -f.width / 2 + step * ci
			local roll = rng:NextNumber()
			if doorU and ri == 1 and math.abs(u - doorU) < 4 then
				continue
			end
			local at, flush, part = wallAt(ctx, f, u, y)
			if not at or not part then
				continue
			end
			local side = wallAt(ctx, f, u + W.X / 2, y + W.Y / 2 - 0.3)
			if not side or math.abs((side - at):Dot(f.n)) > 0.25 or not clearOfPrompts(at) then
				continue
			end
			if flush then
				wallsHit[part] = true
			end
			local cf = faceCF(at + f.n * (W.Z / 2), f.n)
			if roll < odds.Window then
				if not mesh(ctx, "Window", cf) then
					continue -- over the mesh cap: plain wall
				end
				if #b.panes < D.LitPerBuilding and rng:NextNumber() < (if street then 0.5 else 0.25) then
					-- a warm pane over the glass with its own cross bars in front (all hidden by day)
					local pcf = cf * CFrame.new(0, -0.25, -W.Z / 2 - 0.03)
					local pw, ph = W.X * 0.56, W.Y * 0.5
					local pane = block(ctx, Vector3.new(pw, ph, 0.05), pcf, D.LitColor, Enum.Material.Neon)
					if pane then
						pane.Transparency = 1
						table.insert(b.panes, pane)
						for _, size in { Vector3.new(0.14, ph, 0.05), Vector3.new(pw, 0.14, 0.05) } do
							local bar = block(ctx, size, pcf * CFrame.new(0, 0, -0.04), D.TrimColor)
							if bar then
								bar.Transparency = 1
								table.insert(b.bars, bar)
							end
						end
					end
				end
				if (b.style == "Shop" or b.style == "Motel") and street and ri == 1 and awnings < 3 then
					awnings += 1
					local color = pick(rng, D.AwningColors :: { Color3 })
					-- a sloped canopy over the window: a wedge whose tall back side is on the wall
					local aw = Vector3.new(W.X + 1.2, 1.4, 1.8)
					local acf = faceCF(at + f.n * (aw.Z / 2 + 0.05) + Vector3.new(0, W.Y / 2 + 0.9, 0), f.n)
					block(ctx, aw, acf, color, Enum.Material.SmoothPlastic, true)
					block(ctx, Vector3.new(aw.X, 0.35, 0.08), acf * CFrame.new(0, -0.85, -aw.Z / 2 - 0.02), D.TrimColor, Enum.Material.SmoothPlastic)
				end
			elseif roll < odds.Window + odds.Boarded then
				if mesh(ctx, "Boarded", cf * CFrame.Angles(0, 0, math.rad(rng:NextNumber(-6, 6)))) then
					block(ctx, Vector3.new(W.X * 0.9, W.Y * 0.9, 0.06), cf * CFrame.new(0, 0, W.Z / 2 - 0.04), Color3.fromRGB(40, 38, 42))
				end
			elseif roll < odds.Window + odds.Boarded + odds.Broken then
				block(ctx, Vector3.new(W.X * 0.8, W.Y * 0.85, 0.06), cf * CFrame.new(0, 0, W.Z / 2 - 0.04), Color3.fromRGB(28, 30, 36))
				block(ctx, Vector3.new(W.X * 0.95, 0.3, 0.4), cf * CFrame.new(0, -W.Y * 0.45, -0.05), D.TrimColor) -- the sill is all that is left
			end
		end
	end
end

-- Roof: flat spots near the corners get the clutter that belongs to the style.
local ROOF_KINDS: { [string]: { string } } = {
	House = { "Dish", "Laundry", "Antenna", "Solar" },
	Shop = { "AC", "AC", "Solar", "Antenna" },
	Motel = { "AC", "Solar", "Laundry", "Dish", "AC" },
	Tall = { "AC", "Solar", "Antenna", "AC", "Dish" },
	Shack = { "Tarp", "Antenna" },
}

local function roof(ctx: Ctx): boolean
	local b, rng = ctx.b, ctx.rng
	local top = b.cf.Y + b.size.Y / 2
	local hx, hz = b.size.X / 2 - 2.5, b.size.Z / 2 - 2.5
	if hx < 1 or hz < 1 then
		return false
	end
	local spots: { { at: Vector3, part: BasePart } } = {}
	for _, s in { { -1, -1 }, { 1, 1 }, { 1, -1 }, { -1, 1 }, { 0, -1 }, { 0, 1 } } do
		local local_ = Vector3.new(hx * s[1], 0, hz * s[2])
		local p = b.cf:PointToWorldSpace(local_)
		local r = workspace:Raycast(Vector3.new(p.X, top + 6, p.Z), Vector3.new(0, -(b.size.Y + 8), 0), ctx.params)
		if r and r.Normal.Y > 0.95 and r.Position.Y > seaY + 1 and r.Instance:IsA("BasePart") then
			local part = r.Instance :: BasePart
			local s2 = part.Size
			local flatWide = math.max(s2.X, s2.Z) >= 6 and math.min(s2.X, s2.Y, s2.Z) < math.max(s2.X, s2.Z)
			if flatWide and clearOfPrompts(r.Position) then
				table.insert(spots, { at = r.Position, part = part })
			end
		end
	end
	if #spots == 0 then
		return false
	end
	local kinds = ROOF_KINDS[b.style] or ROOF_KINDS.Tall
	local count = math.min(#spots, if b.style == "Shack" or b.style == "House" then 2 else 4)
	local used: { Vector3 } = {}
	local start = rng:NextInteger(1, #kinds)
	for i = 1, count do
		local spot = spots[i]
		local ok = true
		for _, u in used do
			if (u - spot.at).Magnitude < 5 then
				ok = false
			end
		end
		if not ok or not room(ctx) then
			continue
		end
		table.insert(used, spot.at)
		local kind = kinds[(start + i - 2) % #kinds + 1]
		local yaw = CFrame.Angles(0, math.rad(rng:NextInteger(0, 3) * 90 + rng:NextNumber(-8, 8)), 0)
		local base = CFrame.new(spot.at) * (b.cf - b.cf.Position) * yaw
		if kind == "Antenna" then
			local h = rng:NextNumber(5, 8)
			local grey = Color3.fromRGB(150, 152, 158)
			block(ctx, Vector3.new(0.25, h, 0.25), base * CFrame.new(0, h / 2, 0), grey, Enum.Material.Metal)
			block(ctx, Vector3.new(3, 0.18, 0.18), base * CFrame.new(0, h - 0.6, 0), grey, Enum.Material.Metal)
			block(ctx, Vector3.new(2, 0.18, 0.18), base * CFrame.new(0, h - 1.6, 0), grey, Enum.Material.Metal)
		elseif kind == "Solar" then
			local s = block(ctx, Vector3.new(4, 0.2, 2.6), base * CFrame.new(0, 0.9, 0) * CFrame.Angles(math.rad(22), 0, 0), Color3.fromRGB(40, 70, 140), Enum.Material.Glass)
			if s then
				s.Reflectance = 0.15
				s.Transparency = 0
			end
			block(ctx, Vector3.new(3.6, 0.9, 0.2), base * CFrame.new(0, 0.45, 0.9), Color3.fromRGB(180, 182, 188), Enum.Material.Metal)
		elseif kind == "Tarp" then
			block(ctx, Vector3.new(4.5, 0.15, 3.8), base * CFrame.new(0, 0.25, 0) * CFrame.Angles(math.rad(6), 0, math.rad(4)), Color3.fromRGB(50, 120, 210), Enum.Material.Fabric)
		else
			local m = D.Meshes[kind]
			if m then
				mesh(ctx, kind, base * CFrame.new(0, m.Size.Y / 2, 0))
			end
		end
	end
	return true
end

-- Dress one building (fills b.pieces, at most budget pieces).
function Kit.Dress(b: Building, budget: number, keep: { Vector3 })
	if b.dressed then
		return
	end
	b.dressed = true
	keepOut = keep
	table.clear(wallsHit)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { b.inst }
	params.RespectCanCollide = false
	local ctx: Ctx = { b = b, rng = Random.new(b.seed), params = params, budget = budget }
	local rng = ctx.rng
	local bottom = b.cf.Y - b.size.Y / 2
	local top = b.cf.Y + b.size.Y / 2
	local fs = faces(b)
	-- The street side: the face that looks most along b.street (else the model's front).
	local streetFace = fs[3]
	if b.street then
		local best = -2
		for _, f in fs do
			local d = f.n:Dot(b.street)
			if d > best then
				best, streetFace = d, f
			end
		end
	end
	-- 1. The flood: a dark waterline right at the sea; roof trim / gutter along the top of each flush wall.
	for _, f in fs do
		if bottom < seaY then
			band(ctx, f, seaY + 0.35, 0.7, 0.08, Color3.fromRGB(70, 74, 56), Enum.Material.Slate)
		end
		band(ctx, f, top - 0.5, 0.5, 0.35, D.TrimColor, Enum.Material.SmoothPlastic)
	end
	-- 2. A door frame on the street side when the ground floor is above the sea.
	local doorU: number? = nil
	if not b.loot and bottom + 8 > seaY + 1.5 and streetFace.width >= 10 then
		local u = rng:NextNumber(-streetFace.width / 4, streetFace.width / 4)
		local y0 = math.max(bottom, seaY - 0.5)
		local mid = (y0 + bottom + 8) / 2
		local at, flush = wallAt(ctx, streetFace, u, mid)
		if at and flush and clearOfPrompts(at) then
			doorU = u
			local h = bottom + 8 - y0
			local base = faceCF(Vector3.new(at.X, mid, at.Z), streetFace.n)
			block(ctx, Vector3.new(3.6, h, 0.1), base * CFrame.new(0, 0, -0.07), Color3.fromRGB(46, 40, 38))
			block(ctx, Vector3.new(0.5, h, 0.4), base * CFrame.new(-2, 0, -0.2), D.TrimColor)
			block(ctx, Vector3.new(0.5, h, 0.4), base * CFrame.new(2, 0, -0.2), D.TrimColor)
			block(ctx, Vector3.new(4.6, 0.5, 0.45), base * CFrame.new(0, h / 2, -0.22), D.TrimColor)
		end
	end
	-- 3. Roof clutter (before the windows, so a small budget still shows a skyline).
	local flatRoof = roof(ctx)
	-- 4. Windows on the street side, then the lighter salt mark where the water stood longest, then the other sides.
	windows(ctx, streetFace, bottom, top, doorU, true)
	local mark = seaY + rng:NextNumber(D.FloodMark[1], D.FloodMark[2])
	if mark < top - 2 and mark > bottom then
		for _, f in fs do
			band(ctx, f, mark, 0.3, 0.06, Color3.fromRGB(226, 220, 196), Enum.Material.Sand)
		end
	end
	for _, f in fs do
		if f ~= streetFace then
			windows(ctx, f, bottom, top, nil, false)
		end
	end
	-- 5. Moss / rust streaks growing up from the waterline (low and wide, so they read as growth, not a sticker).
	if bottom < seaY and not b.loot then
		for _ = 1, rng:NextInteger(1, 3) do
			local f = pick(rng, fs)
			local u = rng:NextNumber(-f.width / 2 + 3, f.width / 2 - 3)
			local h = rng:NextNumber(0.35, 0.8)
			local y = seaY + 0.7 + h / 2
			local at, flush, part = wallAt(ctx, f, u, y)
			if at and flush and part then
				local metal = part.Material == Enum.Material.Metal or part.Material == Enum.Material.CorrodedMetal or part.Material == Enum.Material.DiamondPlate
				local size = Vector3.new(rng:NextNumber(2.5, 5), h, 0.06)
				block(ctx, size, faceCF(at + f.n * 0.04, f.n),
					if metal then Color3.fromRGB(150, 86, 48) else Color3.fromRGB(78, 112, 60),
					if metal then Enum.Material.CorrodedMetal else Enum.Material.Slate)
			end
		end
	end
	-- 6. One hanging thing: a tire fender on a rope, driftwood caught at the waterline, or (no flat roof) a dish on a wall.
	if rng:NextNumber() < D.HangChance and not b.loot then
		local f = pick(rng, fs)
		local u = rng:NextNumber(-f.width / 2 + 2.5, f.width / 2 - 2.5)
		local what = rng:NextInteger(1, 3)
		if what == 1 then
			local y = seaY + 2.2
			local at, flush = wallAt(ctx, f, u, y)
			if at and flush and clearOfPrompts(at) then
				local cf = faceCF(at + f.n * 0.5, f.n) * CFrame.Angles(math.rad(-12), 0, 0)
				mesh(ctx, "Tire", cf)
				block(ctx, Vector3.new(0.12, 2.2, 0.12), faceCF(at + f.n * 0.25 + Vector3.new(0, 2, 0), f.n), Color3.fromRGB(196, 170, 120), Enum.Material.Fabric)
			end
		elseif what == 2 and bottom < seaY then
			local at, flush = wallAt(ctx, f, u, seaY + 0.4)
			if at and flush and clearOfPrompts(at) then
				-- the stump mesh stands upright: tip it over along the wall
				local cf = faceCF(at + f.n * 0.8 + Vector3.new(0, 0.1, 0), f.n) * CFrame.Angles(0, 0, math.rad(90 + rng:NextNumber(-8, 8)))
				mesh(ctx, "Driftwood", cf)
			end
		elseif not flatRoof and b.style == "House" then
			local at, flush = wallAt(ctx, f, u, top - 3)
			if at and flush then
				mesh(ctx, "Dish", faceCF(at + f.n * 0.9, f.n))
			end
		end
	end
	if not b.loot and D.WallVariants and workspace:GetAttribute("LiteMode") ~= true and not b.varied then
		b.varied = true
		local variant = D.Variants[b.style]
		for part in wallsHit do
			if variant and (part.Material == Enum.Material.SmoothPlastic or part.Material == Enum.Material.Plastic) then
				part.Material = if string.find(variant, "Siding", 1, true) then Enum.Material.WoodPlanks else Enum.Material.Plaster
				part.MaterialVariant = variant
				part.Color = part.Color:Lerp(Color3.new(1, 1, 1), D.WallLighten)
			end
		end
	end
	table.clear(wallsHit)
end

-- A laundry line from a to b (two wall points), with three bits of washing. Pieces go into owner's list.
function Kit.Line(owner: Building, a: Vector3, z: Vector3, budget: number)
	local rng = Random.new(owner.seed + 7)
	local ctx: Ctx = { b = owner, rng = rng, params = RaycastParams.new(), budget = budget }
	local len = (z - a).Magnitude
	local cf = CFrame.lookAt((a + z) / 2, z)
	block(ctx, Vector3.new(0.1, 0.1, len), cf, Color3.fromRGB(236, 232, 220), Enum.Material.Fabric)
	local colors = { Color3.fromRGB(255, 110, 110), Color3.fromRGB(90, 170, 240), Color3.fromRGB(255, 220, 90), Color3.fromRGB(250, 250, 250) }
	for i = 1, 3 do
		local t = i / 4 - 0.5
		local w = rng:NextNumber(1, 1.6)
		local h = rng:NextNumber(1.2, 2)
		block(ctx, Vector3.new(w, h, 0.06), cf * CFrame.new(0, -h / 2, t * len) * CFrame.Angles(0, math.pi / 2, 0), pick(rng, colors), Enum.Material.SmoothPlastic)
	end
end

function Kit.Undress(b: Building)
	for _, p in b.pieces do
		give(p)
	end
	table.clear(b.pieces)
	table.clear(b.panes)
	table.clear(b.bars)
	b.lit = 0
	b.dressed = false
end

-- 0 = dark by day, 1 = warm glow, 2 = warm glow + a PointLight on the first pane.
function Kit.SetLit(b: Building, level: number)
	if b.lit == level then
		return
	end
	b.lit = level
	for _, bar in b.bars do
		bar.Transparency = if level > 0 then 0 else 1
	end
	for i, pane in b.panes do
		pane.Transparency = if level > 0 then 0 else 1
		local light = pane:FindFirstChildWhichIsA("PointLight")
		if level == 2 and i == 1 then
			if not light then
				local l = Instance.new("PointLight")
				l.Color = D.LitColor
				l.Range = 12
				l.Brightness = 1.2
				l.Shadows = false
				l.Parent = pane
			end
		elseif light then
			light:Destroy()
		end
	end
end

return Kit
