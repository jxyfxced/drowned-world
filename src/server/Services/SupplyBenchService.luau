--!strict
-- The crew's stations (brother A, 2026-12-09, like the hits: workbench, shredder, campfire).
--   Core floor (cell 0,0): Workbench + Shredder.
--   Hearth floor (Config.RAFT_HEARTH_CELL, a fixed starter piece): the Campfire; later crafted stations go there too.
-- Workbench: prompt "Craft" opens the Craft panel (client only); CraftingService treats the core as the bench.
-- Shredder: prompt "Shred junk" turns every Junk in your bag into crafting materials (Config.SHRED_*) in the crew's
--   store (raft attributes "Store_<Item>"). Crafting at the bench pays from your bag first, then the store.
-- Campfire: keep it lit. Fuel ("FireFuel", 0..FIRE_MAX_FUEL) burns down, faster at night. "Add wood" takes 1 Plank
--   (store first, then bag). Everything fed counts towards the next level ("FireFed"); "FireLevel" 1..6 never goes
--   down. The bench crafts recipes up to the fire's level while it burns; when it is out, only level 1.
-- The server makes every decision: prompts are server ProximityPrompts; the client never sends a store or fire value.
--
-- Server API:
--   SupplyBenchService.LitFirePos(raft): Vector3?           -- the campfire while it burns (warm by the fire)
--   SupplyBenchService.Count(raft, item): number
--   SupplyBenchService.Take(raft, item, n): boolean        -- all or nothing
--   SupplyBenchService.Add(raft, item, n): number          -- into the store; returns how many fit
--   SupplyBenchService.FireTier(raft): number               -- crafting level the bench gives right now

local AssetService = game:GetService("AssetService")
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local LookRetry = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("LookRetry"))
local Light = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Light")) -- fire lights dim by day
local CanAct = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("CanAct"))
local InventoryService = require(script.Parent:WaitForChild("InventoryService"))
local RaftService = require(script.Parent:WaitForChild("RaftService"))
local SurvivalService = require(script.Parent:WaitForChild("SurvivalService"))

local SupplyBenchService = {}

local STORE = "Store_"
local rng = Random.new()
local lastUse: { [Player]: number } = {}
type Station = {
	raft: Model,
	core: BasePart?,
	hearth: BasePart?,
	storeCounts: { [string]: TextLabel }?, -- the tally board on the Workbench's back
	fireLevel: TextLabel?, -- the floating bar over the campfire
	fireFill: Frame?,
	fireNext: TextLabel?,
	levelStones: { BasePart }?, -- one stone per fire level around the pit, lit = reached
	fire: Fire?,
	light: PointLight?,
	fill: PointLight?,
	flame: BasePart?,
	sparks: ParticleEmitter?,
	shredder: BasePart?,
	bench: BasePart?, -- the Workbench top: drop caught materials here to put them in the store
	pot: BasePart?,
	potSteam: ParticleEmitter?,
	potSoup: BasePart?, -- the top of the pot: water when empty, stew + bubbles while cooking (Config.POT_LOOK)
	potFire: BasePart?, -- the little fire under the pot: lit while food is in
	potBar: Frame?, -- the bar over the pot that fills while you stir
	ladle: BasePart?,
	stirrer: Player?,
	stirLast: { angle: number, at: number, dir: number }?,
	pitCf: CFrame?, -- the fire pit's top centre (level looks grow from here)
	levelDeco: { BasePart }?, -- bonfire pieces that show from attribute MinLevel up (brother A 2026-12-09)
}
local stations: { [Model]: Station } = {}

function SupplyBenchService.Count(raft: Model, item: string): number
	local v = raft:GetAttribute(STORE .. item)
	return if typeof(v) == "number" then v else 0
end

function SupplyBenchService.Take(raft: Model, item: string, n: number): boolean
	local have = SupplyBenchService.Count(raft, item)
	if n <= 0 or have < n then
		return false
	end
	raft:SetAttribute(STORE .. item, have - n)
	return true
end

local function addToStore(raft: Model, item: string, n: number)
	raft:SetAttribute(STORE .. item, math.min(Config.SUPPLY_STORE_MAX, SupplyBenchService.Count(raft, item) + n))
end

-- Put materials in the crew store (the worker crate's "Take", WorkerStashService). Returns how many fit.
function SupplyBenchService.Add(raft: Model, item: string, n: number): number
	local before = SupplyBenchService.Count(raft, item)
	addToStore(raft, item, n)
	return SupplyBenchService.Count(raft, item) - before
end

local function levelFor(fed: number): number
	local level = 1
	for i, need in Config.FIRE_LEVEL_FED do
		if fed >= need then
			level = i
		end
	end
	return level
end

function SupplyBenchService.FireTier(raft: Model): number
	local fuel = raft:GetAttribute("FireFuel")
	local level = raft:GetAttribute("FireLevel")
	if typeof(fuel) == "number" and fuel > 0 and typeof(level) == "number" then
		return level
	end
	return 1
end

-- Where the raft's campfire burns, or nil when it is out or not built (SurvivalService: warm by the fire).
function SupplyBenchService.LitFirePos(raft: Model): Vector3?
	local st = stations[raft]
	local flame = st and st.flame
	local fuel = raft:GetAttribute("FireFuel")
	if flame and flame.Parent and typeof(fuel) == "number" and fuel > 0 then
		return flame.Position
	end
	return nil
end

-- Older emoji only: Roblox fonts do not draw newer ones (wood log, knot) in a billboard.
local EMOJI: { [string]: string } = { Plank = "🟫", Plastic = "🧴", Scrap = "🔩", Rope = "➰" }

local function refresh(st: Station)
	local raft = st.raft
	if st.storeCounts then
		for item, label in st.storeCounts do
			label.Text = tostring(SupplyBenchService.Count(raft, item))
		end
	end
	if st.fire and st.light and st.flame then
		local fuel = (raft:GetAttribute("FireFuel") :: number?) or 0
		local level = (raft:GetAttribute("FireLevel") :: number?) or 1
		local fed = (raft:GetAttribute("FireFed") :: number?) or 0
		local nextNeed = Config.FIRE_LEVEL_FED[level + 1]
		if st.fireLevel and st.fireFill and st.fireNext then
			st.fireLevel.Text = if fuel > 0 then `🔥{level}` else "💨"
			local f = math.clamp(fuel / Config.FIRE_MAX_FUEL, 0, 1)
			st.fireFill.Size = UDim2.fromScale(f, 1)
			-- Red at the empty end, getting yellow as it fills (the gradient covers only the filled part).
			local warm = st.fireFill:FindFirstChildOfClass("UIGradient")
			if warm then
				local red, yellow = Color3.fromRGB(235, 45, 30), Color3.fromRGB(255, 215, 50)
				warm.Color = ColorSequence.new(red, red:Lerp(yellow, math.clamp(f, 0.05, 1)))
			end
			st.fireNext.Text = if nextNeed then `⬆ {math.max(0, math.ceil((nextNeed - fed) / Config.FIRE_FUEL_PER_PLANK))} 🟫` else "MAX"
		end
		if st.levelStones then
			for i, stone in st.levelStones do
				local on = i <= level and fuel > 0
				stone.Material = if on then Enum.Material.CrackedLava else Enum.Material.Slate
				stone.Color = if on then Color3.fromRGB(255, 140, 50) elseif i <= level then Color3.fromRGB(90, 70, 60) else Color3.fromRGB(112, 112, 120)
			end
		end
		local lit = fuel > 0
		st.fire.Enabled = lit
		st.light.Enabled = lit
		-- Bigger from the start, and much bigger each level (brother A 2026-12-10: "make fire originally a bit bigger
		-- and when it levels up it gets bigger and turns into a better fireplace").
		st.fire.Size = 5.5 + level * 2.2
		st.fire.Heat = 8 + level * 3
		st.flame.Transparency = if lit then 0.2 else 1
		st.flame.Size = Vector3.new(2, 2.2, 2) * (1 + (level - 1) * 0.3)
		if st.pitCf then
			-- The flame sits on top of whatever fireplace this level is (brick pit, iron bowl).
			st.flame.CFrame = st.pitCf * CFrame.new(0, if level >= 5 then 4 elseif level >= 4 then 2.4 else 1.4, 0)
		end
		-- Night at the base reads warm and clear (brother A 2026-12-10 "make light at base at night a lot better";
		-- numbers from the niche hits, docs/research/study-objectives-look-2026-12-10.md): a wide warm fire light with
		-- shadows (Roblox caps Range at 60), a bright core in the flames, and a soft fill over the whole deck.
		st.light.Range = math.min(60, Config.BASE_LIGHT.FireRange + (level - 1) * 5)
		Light.SetFull(st.light, Config.BASE_LIGHT.FireBrightness + level * 0.15) -- dimmed by day (LightService)
		st.light.Shadows = true
		local core = st.flame:FindFirstChild("CoreLight") :: PointLight?
		if core then
			core.Enabled = lit
		end
		local fill = st.fill
		if fill then
			-- dim, not dark, when the fire is out: you can still see your deck (and that the fire needs wood)
			Light.SetFull(fill, if lit then Config.BASE_LIGHT.FillBrightness else Config.BASE_LIGHT.FillBrightness * 0.4)
		end
		-- The starter campfire model gives way to the brick pit at level 4 (each level is a new fireplace).
		local hearthPart = st.hearth
		local campMesh = hearthPart and hearthPart:FindFirstChild("CampfireMesh")
		if campMesh and campMesh:IsA("BasePart") then
			campMesh.Transparency = if level >= 4 then 1 else 0
		end
		if st.levelDeco then
			for _, p in st.levelDeco do
				local show = level >= ((p:GetAttribute("MinLevel") :: number?) or 1)
					and level <= ((p:GetAttribute("MaxLevel") :: number?) or 99)
				local wantT = if not show then 1 elseif p.Name == "BeaconFlame" then (if lit then 0.1 else 1) else 0
				if p.Transparency ~= wantT then
					p.Transparency = wantT
				end
				local f = p:FindFirstChildOfClass("Fire")
				if f then
					f.Enabled = show and lit
				end
			end
		end
	end
end

local function part(name: string, size: Vector3, cf: CFrame, color: Color3, material: Enum.Material, parent: Instance): BasePart
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.CanCollide = false
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = material
	if material == Enum.Material.WoodPlanks then
		p.MaterialVariant = Config.LOOK_WOOD_VARIANT.Name -- detailed raft wood; colour = a light tint of it
		p.Color = color:Lerp(Color3.fromRGB(128, 122, 132), 0.6) -- mid tint like the deck (RaftService COLORS)
	end
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = parent
	return p
end

-- Station looks (B-AI): swap a station's block parts for its Studio AI mesh (Config.STATION_MESHES). The blocks
-- stay (made invisible) because they hold the prompts, colliders, fire and boards. Loads once per station kind;
-- if the mesh does not load, the blocks stay visible.
local meshTemplates: { [string]: MeshPart | false } = {}
local function dress(key: string, base: CFrame, floor: BasePart)
	local look = Config.STATION_MESHES[key]
	if not look or look.Mesh == "" then
		return
	end
	task.spawn(function()
		for _ = 1, 4 do -- a failed load is tried again 30 s later (a new asset can still be processing)
			if meshTemplates[key] == nil then
				local ok, result = pcall(function()
					return AssetService:CreateMeshPartAsync(Content.fromUri(look.Mesh), { CollisionFidelity = Enum.CollisionFidelity.Box })
				end)
				if ok and result then
					local t = result :: MeshPart
					if look.Texture ~= "" then
						t.TextureID = look.Texture
					end
					t.Anchored = true
					t.CanCollide = false
					t.CanTouch = false
					t.CanQuery = false
					meshTemplates[key] = t
				else
					warn("[SupplyBench] mesh for " .. key .. " did not load, keeping the blocks:", result)
					meshTemplates[key] = false
					LookRetry.Later("Bench" .. key, function() -- try again later (a new asset can still be processing)
						if meshTemplates[key] == false then
							meshTemplates[key] = nil
						end
					end)
				end
			end
			if meshTemplates[key] or not floor.Parent then
				break
			end
			task.wait(31)
		end
		local template = meshTemplates[key]
		if not template or not floor.Parent then
			return
		end
		local mesh = template:Clone()
		mesh.Name = key .. "Mesh"
		mesh.Size = look.Size
		local height = if look.Tilt ~= 0 then look.Size.Z else look.Size.Y
		mesh.CFrame = base
			* CFrame.new(0, height / 2 + look.Lift, 0)
			* CFrame.Angles(0, math.rad(look.Yaw), 0)
			* CFrame.Angles(math.rad(look.Tilt), 0, 0)
		mesh.Parent = floor
		for _, child in floor:GetChildren() do
			if child:IsA("BasePart") and table.find(look.Hide, child.Name) then
				child.Transparency = 1
			end
		end
	end)
end

local function prompt(parent: Instance, name: string, action: string, object: string): ProximityPrompt
	local pp = Instance.new("ProximityPrompt")
	pp.Name = name
	pp.ActionText = action
	pp.ObjectText = object
	pp.KeyboardKeyCode = Enum.KeyCode.E
	pp.HoldDuration = 0
	pp.MaxActivationDistance = Config.SUPPLY_PROMPT_DISTANCE
	pp.RequiresLineOfSight = false
	pp.Parent = parent
	return pp
end

-- Writing painted on a station's own board (brother A 2026-12-09: "on the workbench directly, not floating").
-- face = the board side players look at.
local function surface(boardPart: BasePart, face: Enum.NormalId): SurfaceGui
	local gui = Instance.new("SurfaceGui")
	gui.Name = "StationSign"
	gui.Face = face
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 50
	gui.LightInfluence = 0.4 -- lit by the sun, still readable at night by the fire
	gui.MaxDistance = 70
	gui.Parent = boardPart
	return gui
end

local function text(parent: Instance, t: string, pos: UDim2, size: UDim2, color: Color3?): TextLabel
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Position = pos
	label.Size = size
	label.Text = t
	label.TextScaled = true
	label.Font = Enum.Font.FredokaOne
	label.TextColor3 = color or Color3.fromRGB(255, 244, 214)
	label.TextStrokeTransparency = 0.5
	label.Parent = parent
	return label
end

-- The player stands near this station on their own crew's raft, and is not spamming.
local function canUse(player: Player, raft: Model, at: BasePart): boolean
	local now = os.clock()
	if now - (lastUse[player] or 0) < Config.SUPPLY_USE_COOLDOWN then
		return false
	end
	if RaftService.GetPlayRaft(player) ~= raft then
		return false
	end
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	if not (root and root:IsA("BasePart")) or (root.Position - at.Position).Magnitude > Config.SUPPLY_PROMPT_DISTANCE + 4 then
		return false
	end
	lastUse[player] = now
	return true
end

local function pickShredOutput(): string
	local total = 0
	for _, w in Config.SHRED_OUTPUT do
		total += w
	end
	local roll = rng:NextNumber(0, total)
	for item, w in Config.SHRED_OUTPUT do
		roll -= w
		if roll <= 0 then
			return item
		end
	end
	return "Plank"
end

-- Put something in the fire (Config.FIRE_ITEMS): fuel now + progress to the next fire level.
local function feedFire(st: Station, item: string, amount: number): boolean
	local what = Config.FIRE_ITEMS[item]
	if not what then
		return false
	end
	local raft = st.raft
	local fuel = (raft:GetAttribute("FireFuel") :: number?) or 0
	raft:SetAttribute("FireFuel", math.min(Config.FIRE_MAX_FUEL, fuel + what.Fuel * amount))
	local fed = ((raft:GetAttribute("FireFed") :: number?) or 0) + what.Fed * amount
	raft:SetAttribute("FireFed", fed)
	local before = (raft:GetAttribute("FireLevel") :: number?) or 1
	local after = math.max(before, levelFor(fed))
	raft:SetAttribute("FireLevel", after)
	-- The first big raft fire: its smoke drifts over the Krewe Float Barn and Big Mardi wakes (saved run flag,
	-- Config.FIRE_BOSSES.BigMardi.AfterFlag / RaftFireLevel; FireBossService builds the barn).
	if after >= Config.FIRE_BOSSES.BigMardi.RaftFireLevel and raft:GetAttribute("Seen_RaftFire") ~= true then
		raft:SetAttribute("Seen_RaftFire", true)
	end
	if st.flame then
		local burst = Instance.new("ParticleEmitter")
		burst.Rate = 0
		burst.Lifetime = NumberRange.new(0.5, 1)
		burst.Speed = NumberRange.new(8, 16)
		burst.SpreadAngle = Vector2.new(30, 30)
		burst.Color = ColorSequence.new(Color3.fromRGB(255, 220, 120), Color3.fromRGB(255, 90, 30))
		burst.Size = NumberSequence.new(0.6, 0)
		burst.EmissionDirection = Enum.NormalId.Top
		burst.Parent = st.flame
		burst:Emit(if after > before then 80 else 25)
		task.delay(1.5, function()
			burst:Destroy()
		end)
	end
	refresh(st)
	return true
end

local function addWood(player: Player, st: Station, at: BasePart)
	if not canUse(player, st.raft, at) then
		return
	end
	local raft = st.raft
	local fuel = (raft:GetAttribute("FireFuel") :: number?) or 0
	if fuel >= Config.FIRE_MAX_FUEL then
		return
	end
	-- Wood goes to the fire OR the workbench, and that choice is final (brother A 2026-12-11: "wood can go in either
	-- one but once it goes in workbench cant be used for fire and vice versa"): the fire never takes the crew store's
	-- planks, only one from your bag (or one you drop on it).
	local paid = InventoryService.Remove(player, "Plank", 1)
	if not paid then
		return
	end
	feedFire(st, "Plank", 1)
end

-- The Pot by the fire (brother A 2026-12-09 "foods in pot", 2026-12-10 "stir it"): put your best fish in, a fire
-- lights under the pot, stir in circles until the bar is full, then everyone near the pot eats.
-- Pot attributes (clients read them): Food = the fish in it (nil = empty), Stir = 0..1, Stirrer = UserId,
-- Recipe = index in Config.POT_RECIPES when your bag had its extras (a better stew; the sign by the pot shows them).
local potEvent: RemoteEvent? = nil

local function showPot(st: Station)
	local pot = st.pot
	if not pot then
		return
	end
	local food = pot:GetAttribute("Food")
	local stir = (pot:GetAttribute("Stir") :: number?) or 0
	local prompt = pot:FindFirstChild("PotPrompt") :: ProximityPrompt?
	if prompt then
		prompt.ActionText = if food then "Stir" else "Put fish in"
		prompt.Enabled = st.stirrer == nil
	end
	if st.potFire then
		local fire = st.potFire:FindFirstChildOfClass("Fire")
		local light = st.potFire:FindFirstChildOfClass("PointLight")
		if fire then
			fire.Enabled = food ~= nil
		end
		if light then -- embers glow a little all the time, bright while cooking (Config.POT_LOOK)
			light.Enabled = true
			light.Brightness = if food then Config.POT_LOOK.CookGlow else Config.POT_LOOK.EmberGlow
		end
		st.potFire.Color = if food then Color3.fromRGB(255, 110, 40) else Color3.fromRGB(120, 36, 18)
	end
	if st.potSoup then
		st.potSoup.Color = if food then Config.POT_LOOK.Soup else Config.POT_LOOK.Water
		local bubbles = st.potSoup:FindFirstChild("Bubbles") :: ParticleEmitter?
		if bubbles then
			bubbles.Rate = if food then Config.POT_LOOK.Bubbles * (1 + 2 * stir) else 0
		end
	end
	local recipeIcon = st.potBar and st.potBar.Parent and st.potBar.Parent:FindFirstChild("RecipeIcon")
	if recipeIcon and recipeIcon:IsA("TextLabel") then
		local recipe = Config.POT_RECIPES[(pot:GetAttribute("Recipe") :: number?) or 0]
		recipeIcon.Text = if recipe then `{recipe.Icon}{recipe.Stars}` else ""
	end
	if st.potBar then
		st.potBar.Size = UDim2.fromScale(math.clamp(stir, 0, 1), 1)
		local gui = st.potBar:FindFirstAncestorOfClass("BillboardGui")
		if gui then
			gui.Enabled = food ~= nil
		end
	end
	if st.potSteam then
		st.potSteam.Rate = if food then 2 + 10 * stir else 2
	end
end

local function placeLadle(st: Station, angle: number)
	local pot, ladle = st.pot, st.ladle
	if not (pot and ladle) then
		return
	end
	local top = pot.Position + Vector3.new(0, pot.Size.X / 2, 0)
	local at = top + Vector3.new(math.cos(angle) * 0.6, 0.6, math.sin(angle) * 0.6)
	-- the handle leans out from the middle, the bowl down in the soup
	ladle.CFrame = CFrame.lookAt(at, at + Vector3.new(math.cos(angle) * 0.35, 1, math.sin(angle) * 0.35)) * CFrame.Angles(-math.pi / 2, 0, 0)
end

local function stopStir(st: Station)
	local p = st.stirrer
	st.stirrer, st.stirLast = nil, nil
	if st.pot then
		st.pot:SetAttribute("Stirrer", nil)
	end
	if p then
		local hum = p.Character and p.Character:FindFirstChildOfClass("Humanoid")
		local ik = hum and hum:FindFirstChild("StirIK")
		if ik then
			ik:Destroy()
		end
		if potEvent and p.Parent then
			potEvent:FireClient(p, "End")
		end
	end
	showPot(st)
end

-- Free spots on the nearest Food Table (Config.PREP_BENCH, RaftService "PrepBenchTop") of this raft within Reach of
-- the pot: up to `want` points on its top, in a row from the end nearest the pot, skipping spots a bowl still sits on.
-- Empty when no table is near or it's full: the bowls then go on the floor by the pot.
local function benchSpots(st: Station, pot: BasePart, want: number): { Vector3 }
	local pb = Config.PREP_BENCH
	local best: BasePart? = nil
	local bestD = pb.Reach
	for _, top in CollectionService:GetTagged("PrepBenchTop") do
		if top:IsA("BasePart") and top:IsDescendantOf(st.raft) then
			local d = Vector3.new(top.Position.X - pot.Position.X, 0, top.Position.Z - pot.Position.Z).Magnitude
			if d <= bestD then
				best, bestD = top, d
			end
		end
	end
	if not best then
		return {}
	end
	local CarryService = require(script.Parent:WaitForChild("CarryService")) :: any
	local taken: { Vector3 } = {}
	for _, p in CarryService.LooseFor(st.raft) do
		table.insert(taken, p.Position)
	end
	-- the spots run along the top's X, leaving the +X end for the cutting board
	local room = best.Size.X - 2
	local step = room / pb.Spots
	local list: { Vector3 } = {}
	for k = 1, pb.Spots do
		local at = (best.CFrame * CFrame.new(-best.Size.X / 2 + 0.2 + step * (k - 0.5), best.Size.Y / 2, 0)).Position
		local free = true
		for _, q in taken do
			if Vector3.new(q.X - at.X, 0, q.Z - at.Z).Magnitude < pb.SpotClear and math.abs(q.Y - at.Y) < 2 then
				free = false
			end
		end
		if free then
			table.insert(list, at)
		end
	end
	-- nearest to the pot first
	table.sort(list, function(a: Vector3, b: Vector3): boolean
		return (a - pot.Position).Magnitude < (b - pot.Position).Magnitude
	end)
	while #list > want do
		table.remove(list)
	end
	return list
end

local function finishCooking(st: Station)
	local pot = st.pot :: BasePart
	local food = pot:GetAttribute("Food")
	local info = typeof(food) == "string" and Config.FISH_TYPES[food] or nil
	local recipe = Config.POT_RECIPES[(pot:GetAttribute("Recipe") :: number?) or 0]
	pot:SetAttribute("Recipe", nil)
	pot:SetAttribute("Food", nil)
	pot:SetAttribute("Stir", 0)
	stopStir(st)
	if info then
		-- Bowls of stew next to the pot, one for each person near (brother A 2026-12-10: "you don't get fed
		-- automatically"): tap a bowl to eat it (CarryService "Eat" things).
		local n = 0
		for _, p in Players:GetPlayers() do
			local root = p.Character and p.Character:FindFirstChild("HumanoidRootPart")
			if root and root:IsA("BasePart") and (root.Position - pot.Position).Magnitude <= Config.POT_SHARE_DISTANCE then
				n += 1
			end
		end
		n = math.clamp(n, 1, Config.POT_BOWLS_MAX)
		local CarryService = require(script.Parent:WaitForChild("CarryService")) :: any
		local deckTop = pot.Position.Y - pot.Size.Y / 2
		local onBench = benchSpots(st, pot, n) -- the Food Table first (Config.PREP_BENCH), the floor if it has no room
		for i = 1, n do
			local a = math.rad(-40 + (i - 1) * (80 / math.max(1, n - 1 + 0.001)))
			local at = onBench[i] or (pot.CFrame * CFrame.Angles(0, a, 0) * CFrame.new(0, 0, -2.6)).Position
			local bowl = CarryService.Spawn(st.raft, "Stew", 1, Vector3.new(at.X, if onBench[i] then at.Y else deckTop, at.Z))
			bowl:SetAttribute("Eat", info.Food * Config.POT_FOOD_MULT * (if recipe then recipe.Mult else 1))
			if recipe then
				bowl:SetAttribute("Recipe", recipe.Name)
				local sign = Instance.new("BillboardGui") -- the meal's picture over its bowl
				sign.Name = "MealIcon"
				sign.Size = UDim2.fromScale(1.6, 1.6)
				sign.StudsOffsetWorldSpace = Vector3.new(0, 1.6, 0)
				sign.MaxDistance = 40
				sign.Parent = bowl
				local t = Instance.new("TextLabel")
				t.BackgroundTransparency = 1
				t.Size = UDim2.fromScale(1, 1)
				t.TextScaled = true
				t.Text = recipe.Icon
				t.Parent = sign
			end
		end
	end
	if st.potSteam then
		st.potSteam:Emit(40)
	end
	showPot(st)
end

local function usePot(player: Player, st: Station, pot: BasePart)
	if not canUse(player, st.raft, pot) or st.stirrer then
		return
	end
	if pot:GetAttribute("Food") == nil then
		local best, bestFood = nil, 0
		for name, info in Config.FISH_TYPES do
			if InventoryService.Get(player, name) > 0 and info.Food > bestFood then
				best, bestFood = name, info.Food
			end
		end
		if not best or not InventoryService.Remove(player, best, 1) then
			return
		end
		pot:SetAttribute("Food", best)
		pot:SetAttribute("Stir", 0)
		-- Meal recipes (Config.POT_RECIPES): the best one you have the extras for goes in with the fish.
		pot:SetAttribute("Recipe", nil)
		for i, recipe in Config.POT_RECIPES do
			local has = true
			for item, n in recipe.Extras do
				if InventoryService.Get(player, item) < n then
					has = false
				end
			end
			if has then
				for item, n in recipe.Extras do
					InventoryService.Remove(player, item, n)
				end
				pot:SetAttribute("Recipe", i)
				break
			end
		end
	end
	-- start stirring: the hand reaches for the ladle (an IK the server makes, so everyone sees it)
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if not (char and hum and st.ladle) then
		showPot(st)
		return
	end
	st.stirrer = player
	pot:SetAttribute("Stirrer", player.UserId)
	local hand = char:FindFirstChild("RightHand")
	local upper = char:FindFirstChild("RightUpperArm")
	local grip = st.ladle:FindFirstChild("Grip")
	if hand and upper and grip then
		local ik = Instance.new("IKControl")
		ik.Name = "StirIK"
		ik.Type = Enum.IKControlType.Position
		ik.ChainRoot = upper
		ik.EndEffector = hand
		ik.Target = grip
		ik.Priority = 5
		ik.Parent = hum
	end
	if potEvent then
		potEvent:FireClient(player, "Start", pot)
	end
	showPot(st)
end

-- A stirring player's hand angle (radians around the pot), sent a few times a second.
local function onStir(player: Player, st: Station, angle: number)
	local pot = st.pot
	if st.stirrer ~= player or not pot or pot:GetAttribute("Food") == nil then
		return
	end
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	if not (root and root:IsA("BasePart")) or (root.Position - pot.Position).Magnitude > Config.POT_STIR_REACH then
		stopStir(st)
		return
	end
	local now = os.clock()
	local last = st.stirLast
	placeLadle(st, angle)
	if last then
		local d = (angle - last.angle + math.pi) % (2 * math.pi) - math.pi
		local maxStep = Config.POT_STIR_MAX_TURNS_PER_SECOND * 2 * math.pi * math.max(now - last.at, 0.03)
		d = math.clamp(d, -maxStep, maxStep)
		local dir = if d > 0 then 1 elseif d < 0 then -1 else 0
		if dir ~= 0 and dir == last.dir then -- only turns that keep going the same way count (no wiggling)
			local stir = ((pot:GetAttribute("Stir") :: number?) or 0) + math.abs(d) / (2 * math.pi * Config.POT_STIR_TURNS)
			pot:SetAttribute("Stir", math.min(1, stir))
			if stir >= 1 then
				finishCooking(st)
				return
			end
			showPot(st)
		end
		st.stirLast = { angle = angle, at = now, dir = if dir ~= 0 then dir else last.dir }
	else
		st.stirLast = { angle = angle, at = now, dir = 0 }
	end
end

local function stationFor(raft: Model): Station
	local st = stations[raft]
	if not st then
		st = { raft = raft }
		stations[raft] = st
	end
	return st :: Station
end

-- Core floor: Workbench (left) + Shredder (right), along the back so the spawn spot in front stays free.
-- A new core = a new raft or a new run: the store and the fire start over.
local function setUpCore(raft: Model, core: BasePart)
	for _, item in Config.SUPPLY_MATERIALS do
		raft:SetAttribute(STORE .. item, 0)
	end
	raft:SetAttribute("FireFuel", Config.FIRE_START_FUEL)
	raft:SetAttribute("FireFed", 0)
	raft:SetAttribute("FireLevel", 1)
	local st = stationFor(raft)
	st.core = core

	local cell = core.Size.X
	local top = core.CFrame * CFrame.new(0, core.Size.Y / 2, -cell * 0.22)
	local wood = Color3.fromRGB(92, 60, 36)
	-- Workbench: a thick top on four legs, a saw and a hammer on it.
	local benchCf = top * CFrame.new(-cell * 0.22, 0, 0)
	local benchTop = part("Workbench", Vector3.new(4.6, 0.6, 2.6), benchCf * CFrame.new(0, 2.9, 0), Color3.fromRGB(128, 84, 50), Enum.Material.WoodPlanks, core)
	benchTop.CanCollide = true
	for _, sx in { -1, 1 } do
		for _, sz in { -1, 1 } do
			part("BenchLeg", Vector3.new(0.5, 2.6, 0.5), benchCf * CFrame.new(sx * 1.9, 1.3, sz * 0.95), wood, Enum.Material.Wood, core)
		end
	end
	part("Saw", Vector3.new(1.8, 0.1, 0.7), benchCf * CFrame.new(-0.8, 3.25, 0.2) * CFrame.Angles(0, math.rad(20), 0), Color3.fromRGB(210, 220, 230), Enum.Material.Metal, core)
	part("SawHandle", Vector3.new(0.5, 0.3, 0.5), benchCf * CFrame.new(0.2, 3.3, 0.55), Color3.fromRGB(220, 60, 50), Enum.Material.SmoothPlastic, core)
	part("Hammer", Vector3.new(0.3, 0.3, 1.4), benchCf * CFrame.new(1.2, 3.35, -0.2), wood, Enum.Material.Wood, core)
	part("HammerHead", Vector3.new(0.8, 0.4, 0.4), benchCf * CFrame.new(1.2, 3.4, -0.9), Color3.fromRGB(90, 95, 105), Enum.Material.Metal, core)
	-- Tally board standing on the back of the bench: the crew's materials, painted on the wood (2 x 2).
	local tally = part("BenchBoard", Vector3.new(4.6, 2.2, 0.25), benchCf * CFrame.new(0, 4.3, -1.2), Color3.fromRGB(92, 60, 36), Enum.Material.WoodPlanks, core)
	for _, sx in { -1, 1 } do
		part("BoardPost", Vector3.new(0.3, 2.6, 0.3), benchCf * CFrame.new(sx * 2.1, 4.1, -1.2), Color3.fromRGB(70, 46, 28), Enum.Material.Wood, core)
	end
	local tallyGui = surface(tally, Enum.NormalId.Back) -- the side facing the front of the bench
	local counts = {}
	for i, item in Config.SUPPLY_MATERIALS do
		local col, row = (i - 1) % 2, math.floor((i - 1) / 2)
		local x, y = 0.04 + col * 0.5, 0.06 + row * 0.47
		text(tallyGui, EMOJI[item] or item, UDim2.fromScale(x, y), UDim2.fromScale(0.16, 0.4))
		counts[item] = text(tallyGui, "0", UDim2.fromScale(x + 0.17, y), UDim2.fromScale(0.27, 0.4))
		counts[item].TextXAlignment = Enum.TextXAlignment.Left
	end
	st.storeCounts = counts

	-- The client opens the Craft panel when this prompt fires (CraftPanel.client.luau); the server has nothing to do.
	prompt(benchTop, "CraftPrompt", "Craft", "Workbench")
	dress("Workbench", benchCf, core)

	-- Shredder: a yellow box with a dark hopper on top, black stripes, a chute, sparks when it runs.
	local shredCf = top * CFrame.new(cell * 0.24, 0, 0)
	local body = part("Shredder", Vector3.new(3.2, 3, 3.2), shredCf * CFrame.new(0, 1.5, 0), Color3.fromRGB(222, 160, 34), Enum.Material.Metal, core)
	body.CanCollide = true
	st.shredder = body
	st.bench = benchTop
	part("ShredStripe", Vector3.new(3.3, 0.5, 3.3), shredCf * CFrame.new(0, 0.6, 0), Color3.fromRGB(30, 30, 35), Enum.Material.SmoothPlastic, core)
	part("Hopper", Vector3.new(3.8, 0.8, 3.8), shredCf * CFrame.new(0, 3.4, 0), Color3.fromRGB(70, 75, 85), Enum.Material.DiamondPlate, core)
	part("HopperMouth", Vector3.new(2.6, 0.1, 2.6), shredCf * CFrame.new(0, 3.82, 0), Color3.fromRGB(15, 15, 18), Enum.Material.SmoothPlastic, core)
	part("Chute", Vector3.new(1.6, 0.3, 1.4), shredCf * CFrame.new(0, 1.2, 2.1) * CFrame.Angles(math.rad(-25), 0, 0), Color3.fromRGB(70, 75, 85), Enum.Material.Metal, core)
	local sparks = Instance.new("ParticleEmitter")
	sparks.Rate = 0
	sparks.Lifetime = NumberRange.new(0.4, 0.8)
	sparks.Speed = NumberRange.new(6, 12)
	sparks.SpreadAngle = Vector2.new(40, 40)
	sparks.Color = ColorSequence.new(Color3.fromRGB(255, 230, 140), Color3.fromRGB(200, 130, 60))
	sparks.Size = NumberSequence.new(0.35, 0)
	sparks.EmissionDirection = Enum.NormalId.Top
	sparks.Parent = body
	st.sparks = sparks
	dress("Shredder", shredCf, core)
	-- A sticker on the Shredder's front: barrel in, materials out (no words). Its own see-through panel just in
	-- front of the Shredder model (B-AI's mesh hides the block body).
	local stickerPanel = part("ShredSticker", Vector3.new(2.6, 0.9, 0.05), shredCf * CFrame.new(0, 3.1, 1.85), Color3.new(1, 1, 1), Enum.Material.SmoothPlastic, core)
	stickerPanel.Transparency = 1
	stickerPanel.CanQuery = false
	local sticker = surface(stickerPanel, Enum.NormalId.Back)
	text(sticker, "🛢 ➜ 🟫🧴🔩", UDim2.fromScale(0.02, 0.05), UDim2.fromScale(0.96, 0.9))
	-- No prompt (brother A 2026-12-09: "no E to shred, you drag items and drop them in"): drop Junk in the hopper.

	refresh(st)
end

-- Hearth floor: the Campfire in the middle (space around it for later crafted stations).
local function setUpHearth(raft: Model, hearth: BasePart)
	local st = stationFor(raft)
	st.hearth = hearth
	local pitCf = hearth.CFrame * CFrame.new(0, hearth.Size.Y / 2, 0)
	-- Six stones ring the pit (just outside B-AI's fire-pit model), one per fire level: a reached level's stone glows like embers while the fire
	-- burns (our own take on the hits' fire meters: the fire itself shows how far it has grown).
	local stones = {}
	for i = 1, #Config.FIRE_LEVEL_FED do
		local a = (i - 1) / #Config.FIRE_LEVEL_FED * math.pi * 2 + math.pi / 2
		local stone = part("LevelStone", Vector3.new(1.2, 0.8, 1.2), pitCf * CFrame.new(math.cos(a) * 4.6, 0.4, math.sin(a) * 4.6) * CFrame.Angles(0, a, math.rad(8)), Color3.fromRGB(112, 112, 120), Enum.Material.Slate, hearth)
		stone:SetAttribute("Level", i)
		table.insert(stones, stone)
	end
	st.levelStones = stones
	for _, yaw in { 35, -40, 95 } do
		part("FireLog", Vector3.new(3.4, 0.7, 0.7), pitCf * CFrame.new(0, 0.5, 0) * CFrame.Angles(0, math.rad(yaw), 0), Color3.fromRGB(110, 66, 34), Enum.Material.Wood, hearth)
	end
	local flame = part("FireCore", Vector3.new(1.4, 1.6, 1.4), pitCf * CFrame.new(0, 1.3, 0), Color3.fromRGB(255, 150, 40), Enum.Material.Neon, hearth)
	flame.Shape = Enum.PartType.Ball
	local fire = Instance.new("Fire")
	fire.Color = Color3.fromRGB(255, 140, 40)
	fire.SecondaryColor = Color3.fromRGB(255, 220, 90)
	fire.Parent = flame
	local light = Instance.new("PointLight")
	light.Color = Color3.fromRGB(255, 170, 80)
	light.Range = 26
	light.Brightness = 1.8
	light.Parent = flame
	local coreLight = Instance.new("PointLight")
	coreLight.Name = "CoreLight"
	coreLight.Color = Color3.fromRGB(255, 200, 120)
	coreLight.Range = 12
	coreLight.Parent = flame
	Light.SetFull(coreLight, 4)
	-- A soft warm fill high over the deck so the whole base is readable at night (no shadows: cheap on phones).
	local fillPart = part("BaseFill", Vector3.new(0.2, 0.2, 0.2), pitCf * CFrame.new(0, Config.BASE_LIGHT.FillHeight, 0), Color3.new(1, 1, 1), Enum.Material.SmoothPlastic, hearth)
	fillPart.Transparency = 1
	fillPart.CanCollide = false
	fillPart.CanQuery = false
	fillPart.CanTouch = false
	local fill = Instance.new("PointLight")
	fill.Name = "BaseFill"
	fill.Color = Config.BASE_LIGHT.FillColor
	fill.Range = Config.BASE_LIGHT.FillRange
	Light.SetFull(fill, Config.BASE_LIGHT.FillBrightness)
	fill.Shadows = false
	fill.Parent = fillPart
	st.fill = fill
	-- A small stack of firewood beside the pit shows where the wood goes.
	for i = 0, 2 do
		part("Firewood", Vector3.new(2.4, 0.6, 0.6), pitCf * CFrame.new(-4, 0.3 + i * 0.55, 2.6 + (i % 2) * 0.3), Color3.fromRGB(150, 96, 52), Enum.Material.Wood, hearth)
	end
	st.flame, st.fire, st.light = flame, fire, light
	st.pitCf = pitCf
	-- The bonfire grows with its level (brother A 2026-12-09 "each level visually upgrades the bonfire"; 2026-12-10
	-- "turns into a better fireplace"): pieces show from MinLevel to MaxLevel, so each level is a new fireplace.
	-- 1: the campfire model. 2: big logs. 3: a log teepee in a stone ring. 4: a red-brick fire pit (the campfire model
	-- goes). 5: an iron fire bowl on the bricks. 6: four tall torch poles round it - a real beacon.
	local deco = {}
	local function at(minLevel: number, p: BasePart, maxLevel: number?)
		p:SetAttribute("MinLevel", minLevel)
		if maxLevel then
			p:SetAttribute("MaxLevel", maxLevel)
		end
		p.Transparency = 1
		table.insert(deco, p)
	end
	local logColor = Color3.fromRGB(110, 66, 34)
	for _, yaw in { 0, 60, 120 } do
		at(2, part("BigLog", Vector3.new(5, 1.1, 1.1), pitCf * CFrame.new(0, 1, 0) * CFrame.Angles(0, math.rad(yaw + 15), 0), logColor, Enum.Material.Wood, hearth), 4)
	end
	for i = 0, 3 do
		local a = i * math.pi / 2 + math.pi / 4
		at(3, part("Teepee", Vector3.new(0.7, 5.2, 0.7), pitCf * CFrame.new(math.cos(a) * 1.3, 2.2, math.sin(a) * 1.3) * CFrame.Angles(0, -a, 0) * CFrame.Angles(0, 0, math.rad(-22)), logColor, Enum.Material.Wood, hearth), 4)
	end
	for i = 1, 10 do
		local a = i / 10 * math.pi * 2
		at(3, part("RingStone", Vector3.new(1.6, 1.1, 1.6), pitCf * CFrame.new(math.cos(a) * 3.6, 0.55, math.sin(a) * 3.6) * CFrame.Angles(0, a, 0), Color3.fromRGB(150, 140, 130), Enum.Material.Slate, hearth), 3)
	end
	-- Level 4+: a round red-brick fire pit, waist high, with a stone rim.
	for i = 1, 14 do
		local a = i / 14 * math.pi * 2
		at(4, part("PitBrick", Vector3.new(1.7, 2.2, 0.9), pitCf * CFrame.new(math.cos(a) * 3.4, 1.1, math.sin(a) * 3.4) * CFrame.Angles(0, -a + math.pi / 2, 0), Color3.fromRGB(176, 82, 58), Enum.Material.Brick, hearth))
		at(4, part("PitRim", Vector3.new(1.9, 0.35, 1.2), pitCf * CFrame.new(math.cos(a) * 3.4, 2.35, math.sin(a) * 3.4) * CFrame.Angles(0, -a + math.pi / 2, 0), Color3.fromRGB(200, 190, 175), Enum.Material.Slate, hearth))
	end
	at(4, part("PitCoals", Vector3.new(5.6, 0.5, 5.6), pitCf * CFrame.new(0, 0.6, 0), Color3.fromRGB(255, 110, 40), Enum.Material.CrackedLava, hearth))
	for i = 0, 5 do
		local a = i / 6 * math.pi * 2
		at(5, part("Basket", Vector3.new(0.45, 3.4, 0.45), pitCf * CFrame.new(math.cos(a) * 2.5, 2.6, math.sin(a) * 2.5) * CFrame.Angles(0, -a, 0) * CFrame.Angles(0, 0, math.rad(-18)), Color3.fromRGB(60, 60, 66), Enum.Material.Metal, hearth))
	end
	-- Level 5+: a wide iron fire bowl sitting on the brick pit.
	local bowl = part("FireBowl", Vector3.new(1.2, 6.4, 6.4), pitCf * CFrame.new(0, 2.6, 0) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(70, 70, 78), Enum.Material.Metal, hearth)
	bowl.Shape = Enum.PartType.Cylinder
	at(5, bowl)
	for _, sx in { -1, 1 } do
		for _, sz in { -1, 1 } do
			local pole = pitCf * CFrame.new(sx * 5.6, 0, sz * 5.6)
			at(6, part("BeaconPole", Vector3.new(0.5, 6, 0.5), pole * CFrame.new(0, 3, 0), Color3.fromRGB(92, 60, 36), Enum.Material.Wood, hearth))
			local top = part("BeaconFlame", Vector3.new(1, 1, 1), pole * CFrame.new(0, 6.4, 0), Color3.fromRGB(255, 160, 50), Enum.Material.Neon, hearth)
			local f = Instance.new("Fire")
			f.Size = 3
			f.Heat = 6
			f.Enabled = false
			f.Parent = top
			at(6, top)
		end
	end
	st.levelDeco = deco
	-- The Pot: a black pot on three legs. Cook a fish here and everyone near eats. It stands in the middle of its own
	-- Kitchen floor (Config.RAFT_KITCHEN_CELL; brother A 2026-12-10 "move cooking to another part of raft clearing
	-- space"), a bit bigger than before; by the fire only on a raft without one.
	local potFloor: BasePart = hearth
	for _, child in raft:GetChildren() do
		if child:IsA("BasePart") and child:GetAttribute("PieceType") == "Kitchen" then
			potFloor = child
		end
	end
	local potCf = if potFloor ~= hearth then potFloor.CFrame * CFrame.new(0, potFloor.Size.Y / 2, 0) * CFrame.Angles(0, math.pi, 0)
		else pitCf * CFrame.new(-4.2, 0, -3)
	-- The look (Config.POT_LOOK, boss 2026-12-14 "a better cooking pot... just visually"): a round iron cauldron with a
	-- rolled lip and two ear handles on three stubby feet, over a little log fire in a ring of stones. The "Pot" part is
	-- the same cylinder as before, now invisible (prompt, steam, ladle and the stir bar use it); the rest is look only.
	local look = Instance.new("Model")
	look.Name = "PotLook"
	look.Parent = potFloor
	local IRON, IRON_HI = Color3.fromRGB(46, 44, 48), Color3.fromRGB(78, 74, 76)
	local function bit(name: string, size: Vector3, cf: CFrame, color: Color3, material: Enum.Material, shape: Enum.PartType?): BasePart
		local b = part(name, size, cf, color, material, look)
		if shape then
			(b :: Part).Shape = shape
		end
		b.CanQuery = false
		b.CanTouch = false
		return b
	end
	local up = CFrame.Angles(0, 0, math.rad(90)) -- a cylinder part's axis (X) pointing up
	for i = 0, 2 do -- stubby cast feet
		local a = i / 3 * math.pi * 2 + math.rad(30)
		bit("PotLeg", Vector3.new(0.34, 1.25, 0.34), potCf * CFrame.new(math.cos(a) * 0.95, 0.6, math.sin(a) * 0.95) * CFrame.Angles(0, -a, 0) * CFrame.Angles(0, 0, math.rad(-8)), IRON, Enum.Material.Metal)
	end
	local belly = bit("PotBelly", Vector3.new(1, 1, 1), potCf * CFrame.new(0, 1.85, 0), IRON, Enum.Material.Metal)
	local bm = Instance.new("SpecialMesh")
	bm.MeshType = Enum.MeshType.Sphere
	bm.Scale = Vector3.new(2.9, 1.95, 2.9) -- a squat round belly
	bm.Parent = belly
	bit("PotNeck", Vector3.new(0.5, 2.3, 2.3), potCf * CFrame.new(0, 2.53, 0) * up, IRON, Enum.Material.Metal, Enum.PartType.Cylinder)
	for i = 0, 11 do -- the rolled lip: a ring of short round bars
		local a = i / 12 * math.pi * 2
		bit("PotLip", Vector3.new(0.66, 0.2, 0.2), potCf * CFrame.new(math.cos(a) * 1.15, 2.8, math.sin(a) * 1.15) * CFrame.Angles(0, -a + math.pi / 2, 0), IRON_HI, Enum.Material.Metal, Enum.PartType.Cylinder)
	end
	for _, sx in { -1, 1 } do -- ear handles
		bit("PotEar", Vector3.new(0.14, 0.55, 0.55), potCf * CFrame.new(sx * 1.5, 2.35, 0), IRON_HI, Enum.Material.Metal, Enum.PartType.Cylinder)
	end
	-- the fire: a ring of stones and three crossed logs round the glowing ember bed (PotFire below)
	for i = 0, 6 do
		local a = i / 7 * math.pi * 2
		local r = 1.55 + (i % 2) * 0.1
		local g = (i % 3) * 10
		bit("PotStone", Vector3.new(0.7, 0.42 + (i % 3) * 0.08, 0.55), potCf * CFrame.new(math.cos(a) * r, 0.2, math.sin(a) * r) * CFrame.Angles(0, -a + i * 0.4, math.rad((i % 3 - 1) * 6)), Color3.fromRGB(122 + g, 118 + g, 112 + g), Enum.Material.Slate)
	end
	for i = 0, 2 do
		bit("PotLog", Vector3.new(2.0, 0.34, 0.34), potCf * CFrame.new(0, 0.2 + i * 0.06, 0) * CFrame.Angles(0, i / 3 * math.pi, math.rad(6)), Color3.fromRGB(92 + i * 10, 62 + i * 6, 40), Enum.Material.Wood, Enum.PartType.Cylinder)
	end
	local pot = part("Pot", Vector3.new(2.6, 1.8, 2.6), potCf * CFrame.new(0, 1.9, 0), Color3.fromRGB(40, 40, 46), Enum.Material.Metal, potFloor)
	pot.Shape = Enum.PartType.Cylinder
	pot.CFrame = potCf * CFrame.new(0, 1.9, 0) * CFrame.Angles(0, 0, math.rad(90))
	pot.Size = Vector3.new(1.8, 2.6, 2.6)
	pot.Transparency = 1 -- the logic shape: PotLook above is what you see
	local soup = part("Soup", Vector3.new(0.1, 2.2, 2.2), potCf * CFrame.new(0, 2.8, 0) * CFrame.Angles(0, 0, math.rad(90)), Config.POT_LOOK.Water, Enum.Material.SmoothPlastic, potFloor)
	;(soup :: Part).Shape = Enum.PartType.Cylinder
	soup.CanQuery = false
	local bubbles = Instance.new("ParticleEmitter") -- pops on the stew while it cooks (showPot sets the rate)
	bubbles.Name = "Bubbles"
	bubbles.Rate = 0
	bubbles.Lifetime = NumberRange.new(0.35, 0.7)
	bubbles.Speed = NumberRange.new(0.2, 0.6)
	bubbles.SpreadAngle = Vector2.new(10, 10)
	bubbles.EmissionDirection = Enum.NormalId.Right -- the soup's X is up
	bubbles.Color = ColorSequence.new(Color3.fromRGB(255, 200, 130))
	bubbles.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.12), NumberSequenceKeypoint.new(0.8, 0.32), NumberSequenceKeypoint.new(1, 0.05) })
	bubbles.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.15), NumberSequenceKeypoint.new(0.85, 0.3), NumberSequenceKeypoint.new(1, 1) })
	bubbles.Parent = soup
	st.potSoup = soup
	local steam = Instance.new("ParticleEmitter")
	steam.Rate = 2
	steam.Lifetime = NumberRange.new(1, 2)
	steam.Speed = NumberRange.new(2, 4)
	steam.Color = ColorSequence.new(Color3.fromRGB(255, 255, 255))
	steam.Transparency = NumberSequence.new(0.4, 1)
	steam.Size = NumberSequence.new(0.8, 2)
	steam.EmissionDirection = Enum.NormalId.Right
	steam.Parent = pot
	st.pot, st.potSteam = pot, steam
	-- the ember bed under the pot: glows a little all the time; flames + bright light while food is in it (showPot)
	local potFire = part("PotFire", Vector3.new(0.12, 1.3, 1.3), potCf * CFrame.new(0, 0.12, 0) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(120, 36, 18), Enum.Material.Neon, potFloor)
	;(potFire :: Part).Shape = Enum.PartType.Cylinder
	potFire.CanQuery = false
	local pf = Instance.new("Fire")
	pf.Size = 2.6
	pf.Heat = 6
	pf.Color = Color3.fromRGB(255, 150, 50)
	pf.SecondaryColor = Color3.fromRGB(255, 70, 20)
	pf.Enabled = false
	pf.Parent = potFire
	local pl = Instance.new("PointLight")
	pl.Color = Color3.fromRGB(255, 140, 60)
	pl.Range = 12
	pl.Brightness = Config.POT_LOOK.EmberGlow
	pl.Parent = potFire
	st.potFire = potFire
	-- the ladle resting in the pot
	local ladle = part("Ladle", Vector3.new(0.22, 2.6, 0.22), pot.CFrame, Color3.fromRGB(150, 100, 60), Enum.Material.Wood, potFloor)
	ladle.CanCollide = false
	ladle.CanQuery = false
	local grip = Instance.new("Attachment")
	grip.Name = "Grip"
	grip.Position = Vector3.new(0, 1.2, 0)
	grip.Parent = ladle
	local bowl = part("LadleBowl", Vector3.new(0.7, 0.3, 0.7), ladle.CFrame * CFrame.new(0, -1.3, 0), Color3.fromRGB(150, 100, 60), Enum.Material.Wood, ladle)
	bowl.CanCollide = false
	local bowlWeld = Instance.new("WeldConstraint")
	bowlWeld.Part0, bowlWeld.Part1 = ladle, bowl
	bowlWeld.Parent = bowl
	bowl.Anchored = false
	st.ladle = ladle
	placeLadle(st, 0.8)
	-- the bar over the pot that fills while you stir
	local bb = Instance.new("BillboardGui")
	bb.Name = "PotBar"
	bb:SetAttribute("KeepBox", true)
	bb.Size = UDim2.fromScale(3.2, 0.5)
	bb.StudsOffsetWorldSpace = Vector3.new(0, 3.2, 0)
	bb.AlwaysOnTop = true
	bb.Enabled = false
	bb.Parent = pot
	local barBack = Instance.new("Frame")
	barBack.Size = UDim2.fromScale(1, 1)
	barBack.BackgroundColor3 = Color3.fromRGB(40, 26, 16)
	barBack.Parent = bb
	Instance.new("UICorner").Parent = barBack
	local barStroke = Instance.new("UIStroke")
	barStroke.Color = Color3.new(1, 1, 1)
	barStroke.Thickness = 2
	barStroke.Parent = barBack
	local barFill = Instance.new("Frame")
	barFill.Size = UDim2.fromScale(0, 1)
	barFill.BackgroundColor3 = Color3.fromRGB(120, 220, 90)
	barFill.Parent = barBack
	Instance.new("UICorner").Parent = barFill
	st.potBar = barFill
	local recipeIcon = text(barBack, "", UDim2.new(0, 0, -1.6, 0), UDim2.new(1, 0, 1.5, 0))
	recipeIcon.Name = "RecipeIcon"
	-- The recipe sign (Config.POT_RECIPES): a little wooden board on a stick by the pot, pictures only:
	-- 🐟 + 🍅 + 🥥 = 🍲 ⭐⭐ and so on.
	local signCf = potCf * CFrame.new(2.4, 0, 1.2) * CFrame.Angles(0, math.rad(-30), 0)
	part("RecipeStick", Vector3.new(0.25, 2.6, 0.25), signCf * CFrame.new(0, 1.3, 0), Color3.fromRGB(120, 82, 50), Enum.Material.Wood, potFloor)
	local board = part("RecipeBoard", Vector3.new(2.6, 1.9, 0.15), signCf * CFrame.new(0, 3.2, 0), Color3.fromRGB(196, 150, 96), Enum.Material.Wood, potFloor)
	board.CanCollide = false
	for _, face in { Enum.NormalId.Front, Enum.NormalId.Back } do
		local gui = surface(board, face)
		gui.Name = "RecipeSign"
		gui.MaxDistance = 40
		local n = #Config.POT_RECIPES
		for i, recipe in Config.POT_RECIPES do
			local parts = { "🐟" }
			for _, item in { "Tomato", "Coconut" } do
				if recipe.Extras[item] then
					table.insert(parts, if item == "Tomato" then "🍅" else "🥥")
				end
			end
			text(gui, `{table.concat(parts, "+")} = {recipe.Icon}{recipe.Stars}`, UDim2.fromScale(0.04, (i - 1) / n + 0.02), UDim2.fromScale(0.92, 1 / n - 0.04), Color3.fromRGB(60, 36, 18)).TextStrokeTransparency = 1
		end
	end
	local potPrompt = prompt(pot, "PotPrompt", "Put fish in", "Pot")
	potPrompt.Triggered:Connect(function(player)
		usePot(player, st, pot)
	end)
	showPot(st)
	dress("Campfire", pitCf, hearth)
	-- The MISSING board is no longer fixed here (brother A 2026-12-11): it is an item you place on any floor
	-- (Config.FLOOR_ADDONS.MissingBoard, RaftService).
	-- Over the fire (brother A 2026-12-10: "instead of board by campfire add UI over it, bar, level and icon"): a
	-- floating 🔥 badge with the level, a fuel bar, and the wood still needed for the next level.
	local bb = Instance.new("BillboardGui")
	bb.Name = "FireBar"
	-- Bigger, thicker and higher (brother A 2026-12-10: "make its UI a bit thicker and larger, probably higher and
	-- noticing; instead of red use red-yellow bar").
	bb.Size = UDim2.fromScale(7.6, 2.4) -- studs: it shrinks with distance like the fire itself (a phone screen is small)
	bb.StudsOffsetWorldSpace = Vector3.new(0, 6.2, 0)
	bb.MaxDistance = 90
	bb.LightInfluence = 0
	bb.Adornee = flame
	bb.Parent = flame
	local badge = Instance.new("Frame")
	badge.Size = UDim2.fromScale(0.3, 1)
	badge.BackgroundColor3 = Color3.fromRGB(60, 34, 20)
	badge.Parent = bb
	local bc = Instance.new("UICorner")
	bc.CornerRadius = UDim.new(1, 0)
	bc.Parent = badge
	local bs = Instance.new("UIStroke")
	bs.Color = Color3.fromRGB(255, 190, 70)
	bs.Thickness = 3
	bs.Parent = badge
	st.fireLevel = text(badge, "🔥 1", UDim2.fromScale(0.08, 0.12), UDim2.fromScale(0.84, 0.76))
	st.fireNext = text(bb, "", UDim2.fromScale(0.35, 0), UDim2.fromScale(0.65, 0.44))
	st.fireNext.TextXAlignment = Enum.TextXAlignment.Left
	local barBack = Instance.new("Frame")
	barBack.Position = UDim2.fromScale(0.35, 0.46)
	barBack.Size = UDim2.fromScale(0.63, 0.48)
	barBack.BackgroundColor3 = Color3.fromRGB(40, 26, 16)
	barBack.Parent = bb
	local bk = Instance.new("UICorner")
	bk.CornerRadius = UDim.new(1, 0)
	bk.Parent = barBack
	local ks = Instance.new("UIStroke")
	ks.Color = Color3.fromRGB(20, 12, 8)
	ks.Thickness = 3
	ks.Parent = barBack
	local fill = Instance.new("Frame")
	fill.Size = UDim2.fromScale(1, 1)
	fill.BackgroundColor3 = Color3.new(1, 1, 1)
	fill.Parent = barBack
	local warm = Instance.new("UIGradient") -- red at the low end, yellow at the full end
	warm.Color = ColorSequence.new(Color3.fromRGB(235, 45, 30), Color3.fromRGB(255, 215, 50))
	warm.Parent = fill
	local fk = Instance.new("UICorner")
	fk.CornerRadius = UDim.new(1, 0)
	fk.Parent = fill
	st.fireFill = fill
	local woodPrompt = prompt(flame, "FirePrompt", "Add wood", "Campfire")
	woodPrompt.Triggered:Connect(function(player)
		addWood(player, st, flame)
	end)
	refresh(st)
end

local function watchRaft(raft: Instance)
	if not raft:IsA("Model") then
		return
	end
	local function onChild(child: Instance)
		if not child:IsA("BasePart") then
			return
		end
		local pieceType = child:GetAttribute("PieceType")
		if pieceType == "Core" then
			task.defer(setUpCore, raft, child)
		elseif pieceType == "Hearth" then
			task.defer(setUpHearth, raft, child)
		end
	end
	raft.ChildAdded:Connect(onChild)
	for _, child in raft:GetChildren() do
		onChild(child)
	end
	raft.AncestryChanged:Connect(function()
		if not raft.Parent then
			stations[raft] = nil
		end
	end)
end

local tidyBusy: { [Model]: boolean } = {}
local function glide(npc: Model, to: Vector3, stopShort: number)
	local start = npc:GetPivot()
	local flat = Vector3.new(to.X - start.X, 0, to.Z - start.Z)
	local dist = flat.Magnitude - stopShort
	if dist <= 0.2 then
		return
	end
	local dir = flat.Unit
	local face = CFrame.lookAt(start.Position, start.Position + dir)
	local t0 = os.clock()
	local seconds = dist / Config.HELPER_TIDY_SPEED
	while npc.Parent do
		local a = math.min(1, (os.clock() - t0) / seconds)
		npc:PivotTo(face + dir * dist * a + Vector3.new(0, math.abs(math.sin(a * dist * 1.2)) * 0.25, 0))
		if a >= 1 then
			break
		end
		task.wait()
	end
end
local function carry(): any -- (CarryService, required late like Start does)
	return require(script.Parent:WaitForChild("CarryService")) :: any
end

-- Helpers feed the fire too (brother A 2026-12-12: "make sure that the NPCs also put stuff in the fire as well, like
-- gas cans and stuff"; Config.HELPER_STOKE). When the fire is low, a free helper walks over with fuel held up over
-- their head, turns to the fire and tosses it in: it flies in an arc and lands with the same flare-up (feedFire) a
-- player's throw gets. Fuel comes from a gas can / junk lying on the deck, or (Hank's job) a log from what you gave
-- him. Wood rule kept: helpers never burn the crew store's planks or a plank lying on the deck (those go to the bench).
local function tossIn(st: Station, npc: Model, thing: BasePart?, item: string, amount: number)
	local flame = st.flame
	if not flame or not flame.Parent then
		return
	end
	pcall(function()
		local CampService = require(script.Parent:WaitForChild("CampService")) :: any
		CampService.Pose(npc, "Throw")
	end)
	local from = npc:GetPivot().Position + Vector3.new(0, 3.5, 0)
	local fly = if thing then thing:Clone() else nil
	if thing then
		thing:Destroy()
	end
	if fly then
		for _, d in fly:GetDescendants() do
			if d:IsA("ProximityPrompt") or d:IsA("Script") or d:IsA("Weld") or d:IsA("WeldConstraint") then
				d:Destroy()
			end
		end
		fly.Name = "Tossed"
		fly.Anchored = true
		fly.CanCollide = false
		fly.CanQuery = false
		fly.CanTouch = false
		for name in fly:GetAttributes() do
			fly:SetAttribute(name, nil)
		end
		fly.CFrame = CFrame.new(from)
		fly.Parent = workspace
		local to = flame.Position
		local t0, seconds = os.clock(), Config.HELPER_STOKE.TossSeconds
		while fly.Parent do
			local a = math.min(1, (os.clock() - t0) / seconds)
			local pos = from:Lerp(to, a) + Vector3.new(0, math.sin(a * math.pi) * 4, 0)
			fly.CFrame = CFrame.new(pos) * CFrame.Angles(a * 6, a * 3, 0)
			if a >= 1 then
				break
			end
			task.wait()
		end
		fly:Destroy()
	end
	if st.raft.Parent then
		feedFire(st, item, amount)
	end
end

-- A free helper on this raft (not out grabbing, tidying or stoking), or nil.
local function freeHelper(raft: Model): Model?
	local camps = workspace:FindFirstChild("Camps")
	if not camps then
		return nil
	end
	for _, crew in camps:GetChildren() do
		if crew:GetAttribute("RaftName") == raft.Name and crew:GetAttribute("Crew") and crew:GetAttribute("Slacking") ~= true then
			local m = crew:FindFirstChildWhichIsA("Model")
			if m and not tidyBusy[m] and m:GetAttribute("Busy") ~= true and m:FindFirstChildOfClass("Humanoid") then
				return m
			end
		end
	end
	return nil
end

-- Walk `npc` over and toss fuel in. `thing` = a loose can/junk to pick up first; nil = a log they carry (their box).
local function stoke(st: Station, npc: Model, thing: BasePart?, item: string, amount: number)
	local flame = st.flame
	if not flame then
		return
	end
	tidyBusy[npc] = true
	npc:SetAttribute("Busy", true)
	task.spawn(function()
		local home = npc:GetPivot()
		local log: BasePart? = nil
		if thing then
			glide(npc, thing.Position, 1.5)
			if not (thing.Parent and thing:GetAttribute("CarriedBy") == nil and thing:GetAttribute("StolenBy") == nil) then
				thing = nil
				item = "" -- someone else took it: nothing to toss
			else
				carry().Steal(thing, npc) -- rides over the helper's head
			end
		else
			local l = Instance.new("Part") -- a log held up over the head (it moves with the helper's PivotTo)
			l.Name = "StokeLog"
			l.Shape = Enum.PartType.Cylinder
			l.Size = Vector3.new(2.6, 0.8, 0.8)
			l.Color = Color3.fromRGB(120, 78, 42)
			l.Material = Enum.Material.Wood
			l.Anchored = true
			l.CanCollide = false
			l.CanQuery = false
			l.CFrame = npc:GetPivot() * CFrame.new(0, 3.4, -0.4)
			l.Parent = npc
			log = l
		end
		if item ~= "" then
			glide(npc, flame.Position, Config.HELPER_STOKE.StopShort)
			if npc.Parent then
				tossIn(st, npc, thing or log, item, amount)
			end
		end
		if log and log.Parent then
			log:Destroy()
		end
		task.wait(0.4)
		glide(npc, home.Position, 0)
		if npc.Parent then
			npc:PivotTo(home)
			pcall(function()
				local CampService = require(script.Parent:WaitForChild("CampService")) :: any
				CampService.Pose(npc, "Idle")
			end)
		end
		tidyBusy[npc] = nil
		npc:SetAttribute("Busy", nil)
	end)
end

-- Is the fire low enough that a helper should feed it? (and lit or out, on a raft with a hearth)
local function fireLow(st: Station, below: number): boolean
	local fuel = (st.raft:GetAttribute("FireFuel") :: number?) or 0
	return st.flame ~= nil and st.hearth ~= nil and fuel < Config.FIRE_MAX_FUEL * below
end

-- A helper's own fuel job (HelperJobService "Fuel", Hank): carry a log from his box to the fire, worth `fuel` fuel.
-- Returns true if a helper set off (then the box is used).
function SupplyBenchService.HelperStoke(raft: Model, npc: Model, fuel: number, below: number): boolean
	local st = stations[raft]
	if not st or tidyBusy[npc] or npc:GetAttribute("Busy") == true or not fireLow(st, below) then
		return false
	end
	stoke(st, npc, nil, "Plank", fuel / Config.FIRE_ITEMS.Plank.Fuel)
	return true
end

-- Loose fuel on the deck when the fire is low: the best can (or junk, only when nearly out) goes in.
local function stokeFromDeck(raft: Model, st: Station): boolean
	local S = Config.HELPER_STOKE
	if not fireLow(st, S.Below) then
		return false
	end
	local fuel = (raft:GetAttribute("FireFuel") :: number?) or 0
	local deckTop = Config.RAFT_DECK_Y + Config.RAFT_PIECE_THICKNESS / 2
	local best: BasePart? = nil
	local bestFuel = 0
	for _, p in carry().LooseFor(raft) do
		local item = p:GetAttribute("Item")
		local what = typeof(item) == "string" and S.Items[item] and Config.FIRE_ITEMS[item]
		if what and p.Position.Y >= deckTop - 0.3 and what.Fuel > bestFuel
			and (item ~= "Junk" or fuel < Config.FIRE_MAX_FUEL * S.JunkBelow) then
			best, bestFuel = p, what.Fuel
		end
	end
	if not best then
		return false
	end
	local npc = freeHelper(raft)
	if not npc then
		return false
	end
	stoke(st, npc, best, best:GetAttribute("Item") :: string, (best:GetAttribute("Amount") :: number?) or 1)
	return true
end

function SupplyBenchService.Init() end

-- Something carried through the air was let go (CarryService): over the fire, the shredder or the pot?
local function onDrop(player: Player, raft: Model, held: BasePart, item: string, amount: number): string?
	local st = stations[raft]
	if not st then
		return nil
	end
	local function near(target: BasePart?): boolean
		if not target or not target.Parent then
			return false
		end
		local d = held.Position - target.Position
		return Vector3.new(d.X, 0, d.Z).Magnitude <= Config.CARRY_DROP_RADIUS and math.abs(d.Y) <= 10
	end
	if near(st.flame) and Config.FIRE_ITEMS[item] then
		feedFire(st, item, amount)
		return "Fire"
	end
	-- Caught materials go in the shredder too, and come out in the crew store on the workbench (brother A
	-- 2026-12-10: "nothing should drop on workbench, it drops in shredder and it adds to workbench").
	if near(st.shredder) and Config.HAND_CATCH[item] then
		addToStore(raft, item, amount)
		if st.sparks then
			st.sparks:Emit(math.min(30, 6 * amount))
		end
		refresh(st)
		return "Shredder"
	end
	if near(st.shredder) and item == "Junk" then
		for _ = 1, amount * Config.SHRED_PER_JUNK do
			addToStore(raft, pickShredOutput(), 1)
		end
		if st.sparks then
			st.sparks:Emit(math.min(40, 8 * amount))
		end
		refresh(st)
		return "Shredder"
	end
	return nil
end

function SupplyBenchService.Start()
	-- Remotes.PotStir  client -> server: ("Angle", number) | ("Stop");  server -> client: ("Start", pot) | ("End")
	local remotes = ReplicatedStorage:FindFirstChild("Remotes")
	if not remotes then
		remotes = Instance.new("Folder")
		remotes.Name = "Remotes"
		remotes.Parent = ReplicatedStorage
	end
	local ev = Instance.new("RemoteEvent")
	ev.Name = "PotStir"
	ev.Parent = remotes
	potEvent = ev
	ev.OnServerEvent:Connect(function(player: Player, kind: unknown, angle: unknown)
		if kind ~= "Stop" and not CanAct.Check(player) then
			return -- down or dead: no stirring (CanAct)
		end
		for _, st in stations do
			if st.stirrer == player then
				if kind == "Angle" and typeof(angle) == "number" and angle == angle and math.abs(angle) < 1e6 then
					onStir(player, st, angle)
				elseif kind == "Stop" then
					stopStir(st)
				end
				return
			end
		end
	end)
	Players.PlayerRemoving:Connect(function(player)
		for _, st in stations do
			if st.stirrer == player then
				stopStir(st)
			end
		end
	end)
	local CarryService = require(script.Parent:WaitForChild("CarryService")) :: any
	CarryService.SetDropHandler(onDrop)
	CarryService.SetStoreAdder(function(raft: Model, item: string, n: number)
		addToStore(raft, item, n)
		local st = stations[raft]
		if st then
			refresh(st)
		end
	end)
	-- Saved helpers tidy the deck (brother A 2026-12-10: "most things are dropped on deck ... for npc to walk up to
	-- which auto puts it in its place"): a free helper walks to a caught material lying on the deck, carries it over
	-- its head to the Workbench and puts it in the crew store, then walks back.
	local function tidy(raft: Model, st: Station)
		if stokeFromDeck(raft, st) then
			return
		end
		local bench = st.shredder -- helpers drop what they pick up into the shredder (it fills the store)
		local camps = workspace:FindFirstChild("Camps")
		if not (bench and bench.Parent and camps) then
			return
		end
		local npc: Model? = nil
		for _, crew in camps:GetChildren() do
			if crew:GetAttribute("RaftName") == raft.Name and crew:GetAttribute("Crew") then
				local m = crew:FindFirstChildWhichIsA("Model")
				-- "Busy": out at the deck edge pulling something from the water (HelperJobService grab)
				if m and not tidyBusy[m] and m:GetAttribute("Busy") ~= true and m:FindFirstChildOfClass("Humanoid") then
					npc = m
					break
				end
			end
		end
		if not npc then
			return
		end
		local target: BasePart? = nil
		local deckTop = Config.RAFT_DECK_Y + Config.RAFT_PIECE_THICKNESS / 2
		for _, p in CarryService.LooseFor(raft) do
			if Config.HAND_CATCH[p:GetAttribute("Item")] and p.Position.Y >= deckTop - 0.3 then
				target = p
				break
			end
		end
		-- Food and drinks lying on the deck go to whoever on the crew needs them most, who eats / drinks it (brother A
		-- 2026-12-11: "it only puts stuff in shredder and leaves food on deck floor").
		local feed: Player? = nil
		if not target then
			for _, p in CarryService.LooseFor(raft) do
				local eat, drink = p:GetAttribute("Eat"), p:GetAttribute("Drink")
				if p.Position.Y >= deckTop - 0.3 and (typeof(eat) == "number" or typeof(drink) == "number") then
					local meter = if typeof(eat) == "number" then "Hunger" else "Thirst"
					local max = if meter == "Hunger" then Config.MAX_HUNGER else Config.MAX_THIRST
					local best, low = nil, max * 0.8 -- only someone who isn't nearly full
					for _, pl in Players:GetPlayers() do
						local v = pl:GetAttribute(meter)
						local hum = pl.Character and pl.Character:FindFirstChildOfClass("Humanoid")
						if typeof(v) == "number" and v < low and hum and hum.Health > 0 and RaftService.GetPlayRaft(pl) == raft then
							best, low = pl, v
						end
					end
					if best then
						target, feed = p, best
						break
					end
				end
			end
		end
		if not target then
			return
		end
		local helper = npc :: Model
		local thing = target :: BasePart
		tidyBusy[helper] = true
		helper:SetAttribute("Busy", true) -- the grab-from-the-water job waits too
		task.spawn(function()
			local home = helper:GetPivot()
			glide(helper, thing.Position, 1.5)
			if thing.Parent and thing:GetAttribute("CarriedBy") == nil and thing:GetAttribute("StolenBy") == nil and feed then
				CarryService.Steal(thing, helper)
				local root = feed.Character and feed.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
				if root then
					glide(helper, root.Position, 3)
				end
				if thing.Parent and feed.Parent and RaftService.GetPlayRaft(feed) == raft then
					local eat, drink = thing:GetAttribute("Eat"), thing:GetAttribute("Drink")
					if typeof(eat) == "number" then
						local FoodService = require(script.Parent:WaitForChild("FoodService")) :: any
						FoodService.Eat(feed, thing:GetAttribute("Item") :: string, eat)
					elseif typeof(drink) == "number" then
						SurvivalService.Drink(feed, drink)
					end
					thing:Destroy()
				elseif thing.Parent then
					CarryService.Release(thing, helper:GetPivot().Position) -- they left: put it back down
				end
			elseif thing.Parent and thing:GetAttribute("CarriedBy") == nil and thing:GetAttribute("StolenBy") == nil then
				local item, amount = thing:GetAttribute("Item") :: string, (thing:GetAttribute("Amount") :: number?) or 1
				CarryService.Steal(thing, helper) -- rides over the helper's head
				glide(helper, bench.Position, 3)
				if thing.Parent and raft.Parent then
					thing:Destroy()
					addToStore(raft, item, amount)
					if st.sparks then
						st.sparks:Emit(12)
					end
					refresh(st)
				end
			end
			glide(helper, home.Position, 0)
			if helper.Parent then
				helper:PivotTo(home)
			end
			tidyBusy[helper] = nil
			helper:SetAttribute("Busy", nil)
		end)
	end
	task.spawn(function()
		while true do
			task.wait(Config.HELPER_TIDY_EVERY)
			for raft, st in stations do
				if raft.Parent then
					tidy(raft, st)
				end
			end
		end
	end)

	local rafts = workspace:WaitForChild("Rafts")
	rafts.ChildAdded:Connect(watchRaft)
	for _, raft in rafts:GetChildren() do
		watchRaft(raft)
	end
	Players.PlayerRemoving:Connect(function(player)
		lastUse[player] = nil
	end)
	local tick = Config.FIRE_TICK_SECONDS
	while true do
		task.wait(tick)
		local night = workspace:GetAttribute("IsNight") == true
		local burn = Config.FIRE_BURN_PER_SECOND * tick * (if night then Config.FIRE_NIGHT_BURN_MULT else 1)
		-- The fire only burns while someone of the crew is out at sea (A-AI play-test 2026-12-11: it burned all through
		-- the lobby and the intro, so a new player landed at a dying fire and it went out on the first evening).
		local atSea: { [Instance]: boolean } = {}
		for _, p in Players:GetPlayers() do
			if p:GetAttribute("InLobby") ~= true then
				local r = RaftService.GetPlayRaft(p)
				if r then
					atSea[r] = true
				end
			end
		end
		for raft, st in stations do
			if not raft.Parent then
				stations[raft] = nil
				continue
			end
			local fuel = (raft:GetAttribute("FireFuel") :: number?) or 0
			if fuel > 0 and st.hearth and st.hearth.Parent and atSea[raft] then
				raft:SetAttribute("FireFuel", math.max(0, fuel - burn))
			end
			refresh(st)
		end
		-- Store counts for the Craft panel of players standing at their bench (display only).
		for _, player in Players:GetPlayers() do
			local raft = RaftService.GetPlayRaft(player)
			local st = raft and stations[raft]
			local core = st and st.core
			local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
			local near = core ~= nil and root ~= nil and root:IsA("BasePart") and (root.Position - core.Position).Magnitude <= Config.CRAFT_BENCH_REACH
			for _, item in Config.SUPPLY_MATERIALS do
				local n = if near and raft then SupplyBenchService.Count(raft, item) else 0
				if player:GetAttribute("Chest_" .. item) ~= n then
					player:SetAttribute("Chest_" .. item, n)
				end
			end
		end
	end
end

return SupplyBenchService
