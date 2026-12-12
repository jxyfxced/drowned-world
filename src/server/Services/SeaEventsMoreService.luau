--!strict
-- Seven more random events (2026-12-11, brother A "everything you missed"; story.md "Things the sea does"). Same system
-- as SeaEventsService: RandomEventService picks when and which (Config.EVENTS bags) and warns; this module registers
-- its kinds with SeaEventsService.Extend, builds with the same helpers (SeaEventsService.Kit) and decides every reward
-- and every hit here on the server. Clients only draw (SeaEvents.client cues, SeaEventsMore.client looks).
--
--   DropGoneWrong (small) the wind blows a supply drop (SupplyDropService) far off its mark, often onto a roof (a map
--                 part tagged IguanaSpot; in a place without the map a half-sunk bus stop). Go and get it first.
--   TollBoat      (small) a barge with a toll-gate arm parks by the raft, two raiders (Soggies in old causeway toll
--                 vests, MutantService) aboard. Pay the bucket (a little Plastic: the crew gets their junk net), beat
--                 both (the crew gets their cash box), or sneak round to the junk net behind the boat: their lamp
--                 sweeps the water and they throw bottles at anyone standing in its light (a red ring first).
--   LightFlyover  (big, at dusk) a Deep Lights saucer crosses the sky and sweeps its beam over the raft (SeaPaths).
--                 Anyone in the beam with nothing over their head (and not under the water) floats up and drops (no
--                 harm). Never caught = coins; it drops glowing deep glass round the raft as it leaves.
--   Waterspout    (big) a twisting spout crosses the water past the raft (SeaPaths). Swimmers and boats too close are
--                 tossed (a little damage); while it is near it flings floating junk (DebrisService) round the raft.
--   PowerBack     (small, at night) a far town's lights flicker on to the east, toward the Last City, for a minute:
--                 radio crackle, a ship's-log line and a 💡 cue pointing there. A story beat, nothing to fight.
--   LouStuck      (small) Captain Lou's skiff flipped while he salvaged a floating billboard; he waves from it (his
--                 swap boat stands empty meanwhile). Help him: he thanks you with coins and a torch, the crew too.
--   ParadeFloat   (big) the Shrimp Fest flamingo float drifts in with music and stops by the raft; its balloons hang
--                 over the water. Pop them for loot; then it drifts on.
--
-- Remotes.RandomEvent (server -> client, besides SeaEventsService's): ("Throw", from, to, seconds), ("Splat", at),
--   ("Lift", seconds), ("Caught", at), ("Toss", away), ("Fling", from, to), ("Orb", from, to), ("Pop", at, color),
--   ("Paid", at), ("Thanks", at). Nothing from a client is trusted: every prompt is checked here (raft, distance, once).
-- Never hurts a player who is Dodging, downed (Health 0) or safe (GearService.IsSafe).

local CollectionService = game:GetService("CollectionService")
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local ItemInfo = require(Shared:WaitForChild("ItemInfo")) :: any
local Places = require(Shared:WaitForChild("Places")) :: any
local SeaPaths = require(Shared:WaitForChild("SeaPaths"))
local ActorService = require(script.Parent:WaitForChild("ActorService")) :: any
local CampService = require(script.Parent:WaitForChild("CampService")) :: any
local DebrisService = require(script.Parent:WaitForChild("DebrisService")) :: any
local GearService = require(script.Parent:WaitForChild("GearService")) :: any
local InventoryService = require(script.Parent:WaitForChild("InventoryService")) :: any
local MutantService = require(script.Parent:WaitForChild("MutantService")) :: any
local SeaEventsService = require(script.Parent:WaitForChild("SeaEventsService")) :: any
local SupplyDropService = require(script.Parent:WaitForChild("SupplyDropService")) :: any

local E = Config.EVENTS :: any -- mixed tables (loot lists): read loosely
local K = SeaEventsService.Kit :: any
local SURFACE = Config.RAFT_DECK_Y + Config.WATER_SURFACE_OFFSET

local SeaEventsMoreService = {}

type Ctx = {
	raft: Model,
	kind: string,
	folder: Folder,
	seconds: number,
	parts: { Instance },
	alive: () -> boolean,
	tell: (...any) -> (),
	tellOne: (Player, ...any) -> (),
	members: () -> { Player },
	done: () -> (),
}

-- What each run left behind that Cleanup must undo (besides ctx.parts, which SeaEventsService destroys).
type Undo = { group: string?, conn: RBXScriptConnection?, lou: Model?, louAt: CFrame?, crate: BasePart? }

local KINDS: { [string]: string } = {
	DropGoneWrong = "The wind blew a supply drop way off. It landed far away.",
	TollBoat = "Raiders parked a toll boat by us. They wanted a toll!",
	LightFlyover = "A Deep Lights saucer swept the raft with its beam. We hid.",
	Waterspout = "A waterspout spun past the raft and threw junk everywhere.",
	PowerBack = "Lights came on far to the east, where the Last City is. Someone has power!",
	LouStuck = "Captain Lou's skiff flipped. He was stuck on a floating sign.",
	ParadeFloat = "The Shrimp Fest float drifted by, music still playing. Balloons!",
}

local rng = Random.new()
local undo: { [Ctx]: Undo } = {}
local count = 0

-- Helpers ------------------------------------------------------------------------------------------------------------

local function now(): number
	return workspace:GetServerTimeNow()
end

-- May this player be hurt right now? (rolling, down or watching a movie: no)
local function hurtable(player: Player, hum: Humanoid): boolean
	return hum.Health > 0 and player:GetAttribute("Dodging") ~= true and player:GetAttribute("Downed") == nil
		and not GearService.IsSafe(player)
end

local function undoOf(ctx: Ctx): Undo
	local u = undo[ctx]
	if not u then
		u = {}
		undo[ctx] = u
	end
	return u :: Undo
end

local function waitWhile(ctx: Ctx, seconds: number)
	local t = os.clock() + seconds
	while ctx.alive() and os.clock() < t do
		task.wait(0.25)
	end
end

local function face(p: Vector3, toward: Vector3): CFrame
	local d = K.flat(toward - p)
	return CFrame.lookAt(p, p + (if d.Magnitude > 1e-3 then d.Unit else Vector3.new(0, 0, -1)))
end

-- A floating thing's stop spot: `out` studs from the raft's edge, around `want` (a flat unit direction from the core),
-- turned away from the trader's boat when it would land on it.
local function stopSpot(raft: Model, want: Vector3, out: number): Vector3
	local core = K.coreOf(raft)
	local trader = K.traderSpot(raft)
	local dist = K.raftReach(raft) + out
	local best = core + want * dist
	for _, deg in { 0, 40, -40, 80, -80, 120, -120, 180 } do
		local a = math.rad(deg)
		local d = Vector3.new(want.X * math.cos(a) - want.Z * math.sin(a), 0, want.X * math.sin(a) + want.Z * math.cos(a))
		local at = core + d * dist
		if (at - trader).Magnitude > 50 then
			return at
		end
		best = at
	end
	return best
end

-- The line a boat comes in and leaves along: square to its stop spot's line from the raft core (so the closest it ever
-- gets is the stop spot itself: it never crosses the raft, even when stopSpot turned the spot round), going the
-- current's way. A flat unit vector.
local function passLine(core: Vector3, stopAt: Vector3, dir: Vector3): Vector3
	local out = K.flat(stopAt - core)
	out = if out.Magnitude > 1e-3 then out.Unit else Vector3.new(-dir.Z, 0, dir.X)
	local t = Vector3.new(-out.Z, 0, out.X)
	return if t:Dot(dir) < 0 then -t else t
end

-- Puts a person model on a deck: facing `cf`, feet on world height `top`.
local function stand(npc: Model, cf: CFrame, top: number)
	npc:PivotTo(cf)
	local box, size = npc:GetBoundingBox()
	npc:PivotTo(npc:GetPivot() + Vector3.new(0, top - (box.Position.Y - size.Y / 2), 0))
end

local function bubble(adornee: BasePart, text: string, seconds: number)
	local g = Instance.new("BillboardGui")
	g.Name = "EventBubble"
	g.Size = UDim2.fromOffset(150, 40)
	g.StudsOffsetWorldSpace = Vector3.new(0, 3.4, 0)
	g.Adornee = adornee
	g.AlwaysOnTop = true
	g.MaxDistance = 90
	local t = Instance.new("TextLabel")
	t.Size = UDim2.fromScale(1, 1)
	t.BackgroundColor3 = Color3.fromRGB(255, 255, 250)
	t.TextColor3 = Color3.fromRGB(40, 40, 50)
	t.Font = Enum.Font.GothamBold
	t.TextScaled = true
	t.Text = text
	t.Parent = g
	Instance.new("UICorner", t).CornerRadius = UDim.new(0.4, 0)
	g.Parent = adornee
	task.delay(seconds, function()
		g:Destroy()
	end)
end

local function iconBoard(p: BasePart, text: string, lift: number)
	local g = Instance.new("BillboardGui")
	g.Name = "EventIcon"
	g.Size = UDim2.fromOffset(64, 40)
	g.StudsOffset = Vector3.new(0, lift, 0)
	g.MaxDistance = 80
	g.AlwaysOnTop = true
	local t = Instance.new("TextLabel")
	t.Size = UDim2.fromScale(1, 1)
	t.BackgroundColor3 = Color3.fromRGB(30, 30, 40)
	t.BackgroundTransparency = 0.25
	t.TextScaled = true
	t.Font = Enum.Font.GothamBold
	t.TextColor3 = Color3.fromRGB(255, 240, 200)
	t.Text = text
	t.Parent = g
	Instance.new("UICorner", t).CornerRadius = UDim.new(0.3, 0)
	g.Parent = p
end

local function meshPiece(parent: Instance, name: string, mesh: string, tex: string, natural: Vector3, want: Vector3, cf: CFrame): Part
	local p = K.part(parent, name, want, cf, Color3.new(1, 1, 1), Enum.Material.SmoothPlastic) :: Part
	local m = Instance.new("SpecialMesh")
	m.MeshType = Enum.MeshType.FileMesh
	m.MeshId = mesh
	m.TextureId = tex
	m.Scale = Vector3.new(want.X / natural.X, want.Y / natural.Y, want.Z / natural.Z)
	m.Parent = p
	return p
end

-- Drop gone wrong -----------------------------------------------------------------------------------------------------

-- A map roof the crate can land on (IguanaSpot parts are flat roofs; drifter decks sit too low to count).
local function roofFor(ctx: Ctx): Vector3?
	local D = E.DropGoneWrong
	local core = K.coreOf(ctx.raft)
	local edge = K.raftReach(ctx.raft)
	local list: { BasePart } = {}
	for _, inst in CollectionService:GetTagged("IguanaSpot") do
		if inst:IsA("BasePart") and inst:IsDescendantOf(workspace) and not inst:IsDescendantOf(ctx.folder)
			and inst.Size.X >= 6 and inst.Size.Z >= 6 then
			local top = inst.Position.Y + inst.Size.Y / 2
			local out = K.flat(inst.Position - core).Magnitude - edge
			if top > SURFACE + 4 and top < SURFACE + (D.RoofMaxHeight or 45) and out >= D.RoofRing[1] and out <= D.RoofRing[2] then
				table.insert(list, inst)
			end
		end
	end
	if #list == 0 or rng:NextNumber() > D.RoofChance then
		return nil
	end
	local roof = list[rng:NextInteger(1, #list)]
	local top = roof.Position.Y + roof.Size.Y / 2
	return Vector3.new(roof.Position.X, top + Config.SUPPLY_DROP.CrateSize.Y / 2, roof.Position.Z)
end

-- No roof in reach: out on the water, half the time on top of a half-sunk bus stop shelter.
local function waterLanding(ctx: Ctx): Vector3
	local D = E.DropGoneWrong
	local at = K.ringSpot(ctx.raft, D.Ring)
	if rng:NextNumber() < 0.5 then
		-- the top of a half-sunk bus stop shelter out there
		local stop, _ = K.tideThing("BusStop")
		stop:PivotTo(CFrame.new(at.X, SURFACE - 0.6, at.Z) * CFrame.Angles(0, rng:NextNumber(0, 6.28), 0))
		stop.Parent = ctx.folder
		table.insert(ctx.parts, stop)
		local shelter = stop:FindFirstChild("Shelter")
		local y = if shelter and shelter:IsA("BasePart") then shelter.Position.Y + shelter.Size.Y / 2 else SURFACE + 2.6
		return Vector3.new(at.X, y + Config.SUPPLY_DROP.CrateSize.Y / 2, at.Z)
	end
	return Vector3.new(at.X, SURFACE + Config.SUPPLY_DROP.CrateSize.Y * 0.3, at.Z)
end

local function runDropGoneWrong(ctx: Ctx)
	local D = E.DropGoneWrong
	local landAt: Vector3 = roofFor(ctx) or waterLanding(ctx)
	local a = rng:NextNumber(0, math.pi * 2)
	local wind = Vector3.new(math.cos(a), 0, math.sin(a)) * D.Wind
	if not SupplyDropService.Drop(ctx.raft, landAt, wind) then
		ctx.done()
		return
	end
	local crate = SupplyDropService.Current()
	undoOf(ctx).crate = crate
	K.marker(ctx, landAt)
	while ctx.alive() do
		if SupplyDropService.Current() ~= crate then
			ctx.done() -- someone opened it (or it sank)
			return
		end
		task.wait(1)
	end
end

-- Toll boat -----------------------------------------------------------------------------------------------------------

local HULL = Color3.fromRGB(50, 90, 160)
local STRIPE = Color3.fromRGB(250, 250, 245)
local RED = Color3.fromRGB(230, 60, 50)

-- The barge, built round its deck-top middle; the front (-Z) faces the raft. Returns the model and its working parts.
local function buildTollBoat(): (Model, { [string]: BasePart })
	local m = Instance.new("Model")
	m.Name = "TollBoat"
	local P: { [string]: BasePart } = {}
	local hull = K.part(m, "Hull", Vector3.new(26, 3, 14), CFrame.new(0, -1.6, 0), HULL, Enum.Material.SmoothPlastic, true)
	m.PrimaryPart = hull
	hull.PivotOffset = CFrame.new(0, 1.6, 0) -- pivot = the deck top
	K.part(m, "Stripe", Vector3.new(26.2, 0.5, 14.2), CFrame.new(0, -0.9, 0), STRIPE, Enum.Material.SmoothPlastic)
	K.part(m, "Deck", Vector3.new(25, 0.3, 13), CFrame.new(0, -0.05, 0), Color3.fromRGB(190, 140, 95), Enum.Material.WoodPlanks, true)
	for i = -1, 1 do
		local tyre = K.part(m, "Tyre", Vector3.new(0.9, 2, 2), CFrame.new(i * 8, -1.2, -7.3) * CFrame.Angles(0, math.rad(90), 0), Color3.fromRGB(35, 35, 38), Enum.Material.SmoothPlastic)
		tyre.Shape = Enum.PartType.Cylinder
	end
	-- the old causeway toll booth, bolted on at the back
	K.part(m, "Booth", Vector3.new(6, 7, 5), CFrame.new(7, 3.5, 3.6), Color3.fromRGB(245, 245, 240), Enum.Material.SmoothPlastic, true)
	K.part(m, "BoothRoof", Vector3.new(7.4, 0.6, 6.4), CFrame.new(7, 7.3, 3.6), RED, Enum.Material.SmoothPlastic, true)
	K.part(m, "BoothWindow", Vector3.new(4.4, 2.6, 0.2), CFrame.new(7, 4.4, 1.05), Color3.fromRGB(150, 210, 240), Enum.Material.Glass)
	local lamp = K.part(m, "Lamp", Vector3.new(1.4, 1.4, 1.4), CFrame.new(7, 8.4, 1.6), Color3.fromRGB(255, 236, 150), Enum.Material.Neon)
	lamp.Shape = Enum.PartType.Ball
	local spot = Instance.new("SpotLight")
	spot.Face = Enum.NormalId.Front
	spot.Range = 40
	spot.Angle = 50
	spot.Brightness = 3
	spot.Color = Color3.fromRGB(255, 230, 150)
	spot.Parent = lamp
	P.Lamp = lamp
	-- the gate arm: a red-and-white pole out over the water, the toll bucket hanging off its end
	K.part(m, "GatePost", Vector3.new(1.2, 3.6, 1.2), CFrame.new(-12, 1.8, -5.6), Color3.fromRGB(255, 205, 60), Enum.Material.SmoothPlastic, true)
	for i = 0, 6 do
		K.part(m, "GateArm", Vector3.new(2, 0.6, 0.6), CFrame.new(-13.6 - i * 2, 3.4, -5.6), if i % 2 == 0 then RED else STRIPE, Enum.Material.SmoothPlastic)
	end
	local bucket = K.part(m, "Bucket", Vector3.new(2, 2.2, 2.2), CFrame.new(-26, 1.4, -5.6) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(255, 205, 60), Enum.Material.SmoothPlastic)
	bucket.Shape = Enum.PartType.Cylinder
	K.part(m, "BucketRope", Vector3.new(0.15, 1.6, 0.15), CFrame.new(-26, 2.9, -5.6), Color3.fromRGB(200, 180, 140), Enum.Material.Fabric)
	P.Bucket = bucket
	-- the chain boom off the other end: orange floats in a line (they block the water)
	for i = 1, 6 do
		local f = K.part(m, "BoomFloat", Vector3.new(1.6, 1.6, 1.6), CFrame.new(13 + i * 3, -1.1, -2), Color3.fromRGB(255, 130, 40), Enum.Material.SmoothPlastic)
		f.Shape = Enum.PartType.Ball
	end
	K.part(m, "BoomChain", Vector3.new(18, 0.3, 0.3), CFrame.new(22, -1, -2), Color3.fromRGB(80, 80, 85), Enum.Material.Metal)
	-- the cash box on deck (opens when both raiders are beaten)
	local box = K.part(m, "CashBox", Vector3.new(2.6, 1.8, 1.8), CFrame.new(-1, 0.9, 4.6), Color3.fromRGB(110, 120, 130), Enum.Material.Metal, true)
	K.part(m, "CashBand", Vector3.new(2.7, 0.35, 1.9), CFrame.new(-1, 1.2, 4.6), Color3.fromRGB(255, 205, 60), Enum.Material.Metal)
	P.CashBox = box
	-- a ladder up from the water at the front
	local ladder = Instance.new("TrussPart")
	ladder.Name = "Ladder"
	ladder.Size = Vector3.new(2, 4, 2)
	ladder.CFrame = CFrame.new(0, -1.6, -8)
	ladder.Color = Color3.fromRGB(255, 205, 60)
	ladder.Anchored = true
	ladder.CanTouch = false
	ladder.Parent = m
	-- their junk net, towed behind: three sacks on a heap of floating junk
	local heap = K.part(m, "JunkNet", Vector3.new(10, 1.6, 7), CFrame.new(0, -1.2, 17), Color3.fromRGB(60, 120, 80), Enum.Material.Fabric, true)
	heap.Shape = Enum.PartType.Cylinder
	heap.Size = Vector3.new(1.6, 10, 10)
	heap.CFrame = CFrame.new(0, -1.1, 17) * CFrame.Angles(0, 0, math.rad(90))
	K.part(m, "JunkPlank", Vector3.new(7, 0.4, 1.2), CFrame.new(-1, -0.1, 15) * CFrame.Angles(0, 0.4, 0.1), Color3.fromRGB(170, 120, 80), Enum.Material.WoodPlanks)
	K.part(m, "JunkCooler", Vector3.new(2.4, 1.4, 1.6), CFrame.new(3, 0.3, 19), Color3.fromRGB(80, 170, 230), Enum.Material.SmoothPlastic)
	K.part(m, "TowLine", Vector3.new(0.2, 0.2, 9), CFrame.new(0, -0.6, 11), Color3.fromRGB(200, 180, 140), Enum.Material.Fabric)
	P.Heap = heap
	return m, P
end

local function raidersOf(group: string): { Model }
	local list = {}
	local folder = workspace:FindFirstChild("Mutants")
	if folder then
		for _, m in folder:GetChildren() do
			if m:IsA("Model") and m:GetAttribute("Group") == group and m:GetAttribute("State") ~= "Beaten" then
				table.insert(list, m)
			end
		end
	end
	return list
end

local function runTollBoat(ctx: Ctx)
	local T = E.TollBoat
	local raft = ctx.raft
	local core = K.coreOf(raft)
	local dir = K.currentDirection()
	local stopFlat = stopSpot(raft, -dir, T.Stop) -- up-current: in the way
	local deckY = SURFACE + 1.3
	local stopAt = Vector3.new(stopFlat.X, deckY, stopFlat.Z)
	local look = face(stopAt, core)
	local pass = passLine(core, stopAt, dir)
	local from = stopAt - pass * T.From
	local boat, P = buildTollBoat()
	boat:PivotTo(CFrame.new(from) * look.Rotation)
	boat:SetAttribute("RaftName", raft.Name)
	boat.Parent = ctx.folder
	table.insert(ctx.parts, boat)
	local spot = K.marker(ctx, from)
	K.glide(boat, boat:GetPivot(), look, T.InSeconds, ctx.alive)
	if not ctx.alive() then
		return
	end
	spot.Position = stopAt + Vector3.new(0, 4, 0)

	count += 1
	local group = "Toll_" .. raft.Name .. "_" .. count
	local u = undoOf(ctx)
	u.group = group
	local area = { cf = CFrame.new(stopAt) * look.Rotation, half = Vector2.new(11, 5) }
	for i = 1, T.Raiders do
		pcall(MutantService.Spawn, T.RaiderLine, T.RaiderStage, area, group, Vector2.new(-7 + (i - 1) * 8, -2))
	end
	local paid, beaten, opened, leaving = false, false, false, false
	local toward = K.flat(look.LookVector)
	boat:SetAttribute("LampDX", toward.X)
	boat:SetAttribute("LampDZ", toward.Z)
	boat:SetAttribute("LampSweep", math.rad(T.LampSweep))
	boat:SetAttribute("LampSpeed", T.LampSpeed)
	boat:SetAttribute("LampRange", T.LampRange)
	boat:SetAttribute("LampHalfAngle", math.rad(T.LampHalfAngle))
	boat:SetAttribute("LampT0", now())
	boat:SetAttribute("LampOn", true)

	-- pay: the bucket wants a little of something cheap
	local icons = ""
	for item, n in T.Toll do
		local icon = (ItemInfo.Get(item) or {}).Icon or "?"
		icons ..= string.rep(icon, math.min(3, n))
	end
	iconBoard(P.Bucket, icons, 2.6)
	local payPrompt = K.prompt(P.Bucket, "Pay", 0.6, 10) :: ProximityPrompt
	local boxPrompt = K.prompt(P.CashBox, "Open", 0.8, 9) :: ProximityPrompt
	boxPrompt.Enabled = false
	local sackPrompts: { ProximityPrompt } = {}

	local function lampOff()
		boat:SetAttribute("LampOn", false)
		payPrompt.Enabled = false
	end

	payPrompt.Triggered:Connect(function(player: Player)
		if paid or beaten or leaving or not K.canTake(ctx, player, P.Bucket.Position, 14) then
			return
		end
		for item, n in T.Toll do
			if InventoryService.Get(player, item) < n then
				ctx.tellOne(player, "Need", item)
				return
			end
		end
		for item, n in T.Toll do
			if not InventoryService.Remove(player, item, n) then
				return
			end
		end
		paid = true
		lampOff()
		MutantService.Clear(group) -- they wave you by and duck into the booth
		ctx.tell("Paid", P.Bucket.Position)
		K.giveCrew(ctx, T.PayLoot, P.Heap.Position)
	end)
	boxPrompt.Triggered:Connect(function(player: Player)
		if opened or not beaten or not K.canTake(ctx, player, P.CashBox.Position, 12) then
			return
		end
		opened = true
		boxPrompt.Enabled = false
		K.giveCrew(ctx, T.FightLoot, P.CashBox.Position)
	end)
	u.conn = MutantService.Beaten:Connect(function(g: string?)
		if g == group and MutantService.Alive(group) == 0 and not paid then
			beaten = true
			lampOff()
			boxPrompt.Enabled = true
		end
	end)
	-- sneak: the sacks on their junk net, behind the boat
	for i = 1, 3 do
		local at = P.Heap.Position + look.RightVector * (i - 2) * 3 + Vector3.new(0, 1.6, 0)
		local sack = K.lootSack(boat, CFrame.new(at)) :: BasePart
		local pr = K.prompt(sack, "Grab", 0.3, 9) :: ProximityPrompt
		table.insert(sackPrompts, pr)
		local loot = T.SackLoot[(i - 1) % #T.SackLoot + 1]
		local used = false
		pr.Triggered:Connect(function(player: Player)
			if used or not K.canTake(ctx, player, sack.Position, 13) then
				return
			end
			used = true
			K.give(ctx, player, loot, sack.Position)
			sack:Destroy()
		end)
	end

	-- the lamp and the bottles
	local lamp = P.Lamp
	local range, half = T.LampRange, math.rad(T.LampHalfAngle)
	local nextThrow = 0
	local stayUntil = os.clock() + math.max(10, ctx.seconds - T.InSeconds - T.LeaveSeconds - 1)
	local doneAt: number? = nil
	while ctx.alive() do
		local clock = os.clock()
		if (paid or opened) and not doneAt then
			doneAt = clock + 4 -- a moment to see it, then they motor off
		end
		if clock >= stayUntil or (doneAt and clock >= doneAt) then
			break
		end
		if boat:GetAttribute("LampOn") == true and clock >= nextThrow then
			local raiders = raidersOf(group)
			if #raiders > 0 then
				local lampAt = lamp.Position
				local beam = SeaPaths.LampDir(boat, now())
				local target: BasePart? = nil
				local bestD = math.huge
				for _, player in ctx.members() do
					local root, hum = K.rootOf(player)
					if root and hum and hurtable(player, hum) and root.Position.Y > SURFACE - 3 then
						local v = K.flat(root.Position - lampAt)
						local d = v.Magnitude
						if d > 2 and d <= range and d < bestD and v.Unit:Dot(beam) >= math.cos(half) then
							target, bestD = root, d
						end
					end
				end
				if target then
					nextThrow = clock + T.ThrowEvery
					local fromAt = raiders[rng:NextInteger(1, #raiders)]:GetPivot().Position + Vector3.new(0, 2, 0)
					local to = Vector3.new(target.Position.X, target.Position.Y - 2.5, target.Position.Z)
					ctx.tell("Throw", fromAt, to, T.ThrowSeconds)
					task.delay(T.ThrowSeconds, function()
						if not ctx.alive() then
							return
						end
						ctx.tell("Splat", to)
						for _, player in ctx.members() do
							local root, hum = K.rootOf(player)
							if root and hum and hurtable(player, hum) and K.flat(root.Position - to).Magnitude <= T.ThrowRadius
								and math.abs(root.Position.Y - to.Y) < 7 then
								GearService.Hurt(hum, T.ThrowDamage)
							end
						end
					end)
				end
			end
		end
		task.wait(0.25)
	end
	if not ctx.alive() then
		return
	end
	-- they leave
	leaving = true
	lampOff()
	boxPrompt.Enabled = false
	for _, pr in sackPrompts do
		pr.Enabled = false
	end
	MutantService.Clear(group)
	local here = boat:GetPivot()
	K.glide(boat, here, here + pass * T.From * 0.6, T.LeaveSeconds, ctx.alive)
	ctx.done()
end

-- Light flyover -------------------------------------------------------------------------------------------------------

local function covered(ctx: Ctx, character: Model, root: BasePart): boolean
	if root.Position.Y < SURFACE - 1.5 then
		return true -- under the water
	end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { character, ctx.folder }
	params.IgnoreWater = true
	return workspace:Raycast(root.Position + Vector3.new(0, 2.5, 0), Vector3.new(0, E.LightFlyover.CoverRay, 0), params) ~= nil
end

local function runLightFlyover(ctx: Ctx)
	local L = E.LightFlyover
	local core = K.coreOf(ctx.raft)
	local a = rng:NextNumber(0, math.pi * 2)
	local d = Vector3.new(math.cos(a), 0, math.sin(a))
	local spot = K.marker(ctx, core - d * L.From)
	spot:SetAttribute("CX", core.X)
	spot:SetAttribute("CZ", core.Z)
	spot:SetAttribute("DX", d.X)
	spot:SetAttribute("DZ", d.Z)
	spot:SetAttribute("R", math.max(8, (K.raftReach(ctx.raft) - Config.RAFT_CELL_SIZE * 0.75) * 0.8))
	spot:SetAttribute("From", L.From)
	spot:SetAttribute("Y", SURFACE + L.Height)
	spot:SetAttribute("In", L.InSeconds)
	spot:SetAttribute("Hover", L.HoverSeconds)
	spot:SetAttribute("Out", L.OutSeconds)
	spot:SetAttribute("T0", now())
	local t0 = os.clock()
	local caught: { [Player]: boolean } = {}
	local lastLift: { [Player]: number } = {}
	local swept = false
	local orbsLeft = 0
	while ctx.alive() do
		local t = os.clock() - t0
		local at, beam = SeaPaths.Flyover(spot, now())
		spot.Position = at
		if beam then
			for _, player in ctx.members() do
				local root, hum = K.rootOf(player)
				local character = player.Character
				if root and hum and character and player:GetAttribute("Dodging") ~= true and player:GetAttribute("Downed") == nil
					and not GearService.IsSafe(player)
					and os.clock() - (lastLift[player] or -99) > L.LiftSeconds + 1.5
					and K.flat(root.Position - at).Magnitude <= L.BeamRadius and not covered(ctx, character, root) then
					caught[player] = true
					lastLift[player] = os.clock()
					ctx.tellOne(player, "Lift", L.LiftSeconds)
					ctx.tell("Caught", root.Position)
				end
			end
		elseif not swept and t > L.InSeconds + L.HoverSeconds then
			swept = true
			-- hidden the whole time: coins
			for _, player in ctx.members() do
				local root = K.rootOf(player)
				if root and not caught[player] and K.flat(root.Position - core).Magnitude <= E.RewardRaftReach then
					K.give(ctx, player, { Coins = L.HideCoins }, root.Position)
				end
			end
			-- deep glass drops round the raft as it goes
			local taken = {}
			for _ = 1, L.Orbs do
				local p = K.ringSpot(ctx.raft, L.OrbRing, taken, 8)
				table.insert(taken, p)
				local orb = K.part(ctx.folder, "DeepGlass", Vector3.new(1.8, 1.8, 1.8), CFrame.new(p.X, SURFACE + 0.7, p.Z), Color3.fromRGB(120, 240, 255), Enum.Material.Neon) :: Part
				orb.Shape = Enum.PartType.Ball
				local glow = Instance.new("PointLight")
				glow.Color = orb.Color
				glow.Range = 10
				glow.Brightness = 1.5
				glow.Parent = orb
				K.sparkles(orb, Color3.fromRGB(170, 250, 255), 5)
				table.insert(ctx.parts, orb)
				ctx.tell("Orb", at, orb.Position)
				orbsLeft += 1
				local pr = K.prompt(orb, "Grab", 0.2, 10) :: ProximityPrompt
				local used = false
				pr.Triggered:Connect(function(player: Player)
					if used or not K.canTake(ctx, player, orb.Position, 14) then
						return
					end
					used = true
					orbsLeft -= 1
					K.give(ctx, player, { Coins = L.OrbCoins }, orb.Position)
					orb:Destroy()
				end)
			end
		end
		if swept and orbsLeft <= 0 and t > L.InSeconds + L.HoverSeconds + L.OutSeconds then
			ctx.done()
			return
		end
		task.wait(0.2)
	end
end

-- Waterspout ----------------------------------------------------------------------------------------------------------

local function runWaterspout(ctx: Ctx)
	local W = E.Waterspout
	local raft = ctx.raft
	local core = K.coreOf(raft)
	local edge = K.raftReach(raft)
	local a = rng:NextNumber(0, math.pi * 2)
	local dir = Vector3.new(math.cos(a), 0, math.sin(a))
	local side = Vector3.new(-dir.Z, 0, dir.X) * (if rng:NextNumber() < 0.5 then 1 else -1)
	local wiggle = 6
	local closest = core + side * (edge + W.Radius + wiggle + rng:NextNumber(W.Gap[1], W.Gap[2]))
	local A = closest - dir * W.Length / 2
	local B = closest + dir * W.Length / 2
	local spot = K.marker(ctx, A)
	spot:SetAttribute("AX", A.X)
	spot:SetAttribute("AZ", A.Z)
	spot:SetAttribute("BX", B.X)
	spot:SetAttribute("BZ", B.Z)
	spot:SetAttribute("Y", SURFACE)
	spot:SetAttribute("Pass", W.PassSeconds)
	spot:SetAttribute("W", wiggle)
	spot:SetAttribute("H", W.Height)
	spot:SetAttribute("T0", now())
	local t0 = os.clock()
	local lastToss: { [Player]: number } = {}
	local flung = 0
	local nextFling = 0
	while ctx.alive() do
		local clock = os.clock()
		local at = SeaPaths.Spout(spot, now())
		spot.Position = at + Vector3.new(0, 8, 0)
		for _, player in ctx.members() do
			local root, hum = K.rootOf(player)
			if root and hum and hurtable(player, hum) and clock - (lastToss[player] or -99) >= W.TossCooldown
				and K.flat(root.Position - at).Magnitude <= W.Radius and root.Position.Y < SURFACE + W.Height then
				lastToss[player] = clock
				local away = K.flat(root.Position - at)
				away = if away.Magnitude > 0.5 then away.Unit else dir
				GearService.Hurt(hum, W.TossDamage)
				ctx.tellOne(player, "Toss", away)
			end
		end
		-- flings junk round the raft while it is near
		if flung < W.FlingMax and clock >= nextFling and K.flat(at - core).Magnitude - edge <= W.FlingNear then
			nextFling = clock + W.FlingEvery
			local toRaft = K.flat(core - at)
			toRaft = if toRaft.Magnitude > 1e-3 then toRaft.Unit else -side
			local turn = rng:NextNumber(-1, 1)
			local d = Vector3.new(toRaft.X * math.cos(turn) - toRaft.Z * math.sin(turn), 0, toRaft.X * math.sin(turn) + toRaft.Z * math.cos(turn))
			local land = K.flat(at) + d * rng:NextNumber(10, 28)
			local fromCore = K.flat(land - core)
			if fromCore.Magnitude < edge + 5 then
				fromCore = (if fromCore.Magnitude > 1e-3 then fromCore.Unit else side) * (edge + 5)
			end
			local ok = pcall(DebrisService.Spawn, raft, nil, fromCore)
			if ok then
				flung += 1
				ctx.tell("Fling", at + Vector3.new(0, 20, 0), Vector3.new(core.X, SURFACE, core.Z) + fromCore)
			end
		end
		if clock - t0 >= W.PassSeconds then
			ctx.done()
			return
		end
		task.wait(0.2)
	end
end

-- The power is back ---------------------------------------------------------------------------------------------------

local function runPowerBack(ctx: Ctx)
	local P = E.PowerBack
	local core = K.coreOf(ctx.raft)
	local east = K.flat(Places.EAST)
	east = if east.Magnitude > 1e-3 then east.Unit else Vector3.new(1, 0, 0)
	-- The marker stays near enough to stream in to every crewmate (the place streams the map); the town itself is drawn
	-- "Far" studs further on by SeaEventsMore.client. The cue points along the same line.
	local near = math.min(P.Distance, 180)
	local spot = K.marker(ctx, core + east * near)
	spot:SetAttribute("Far", P.Distance - near)
	spot:SetAttribute("DX", east.X)
	spot:SetAttribute("DZ", east.Z)
	spot:SetAttribute("Width", P.Width)
	spot:SetAttribute("Lights", P.Lights)
	spot:SetAttribute("T0", now())
	ctx.tell("Radio", core)
	while ctx.alive() do
		task.wait(1)
	end
end

-- Lou is stuck --------------------------------------------------------------------------------------------------------

-- Lou leaves his swap boat (or comes back): his Shop prompt and 🛒 sign go off, and "Away" tells TraderLife.client
-- not to turn him (it would put him back behind the counter on that screen).
local function awayFromBoat(npc: Model, away: boolean)
	npc:SetAttribute("Away", if away then true else nil)
	for _, d in npc:GetDescendants() do
		if d:IsA("ProximityPrompt") and d.Name == "ShopPrompt" then
			d.Enabled = not away
		elseif d:IsA("BillboardGui") and d.Name == "ShopSign" then
			d.Enabled = not away
		end
	end
end

local function traderLou(raft: Model): Model?
	local traders = workspace:FindFirstChild("Traders")
	local boat = traders and traders:FindFirstChild("Trader_" .. raft.Name)
	local npc = boat and boat:FindFirstChild("Trader")
	return if npc and npc:IsA("Model") then npc else nil
end

-- A road billboard knocked flat, floating on its back on two barrels, and Lou's skiff upside down beside it.
local function buildBillboard(at: Vector3, toward: Vector3): (Model, number)
	local m = Instance.new("Model")
	m.Name = "LouBillboard"
	local cf = face(Vector3.new(at.X, SURFACE + 0.4, at.Z), toward)
	local board = K.part(m, "Board", Vector3.new(16, 0.8, 9), cf, Color3.fromRGB(245, 245, 240), Enum.Material.SmoothPlastic, true)
	m.PrimaryPart = board
	K.part(m, "Sky", Vector3.new(15, 0.1, 8), cf * CFrame.new(0, 0.45, 0), Color3.fromRGB(110, 200, 245), Enum.Material.SmoothPlastic)
	local sun = K.part(m, "Sun", Vector3.new(0.1, 4.4, 4.4), cf * CFrame.new(-4.5, 0.52, -1.2) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(255, 215, 70), Enum.Material.SmoothPlastic)
	sun.Shape = Enum.PartType.Cylinder
	K.part(m, "Wave", Vector3.new(15, 0.1, 2), cf * CFrame.new(0, 0.5, 2.6), Color3.fromRGB(40, 120, 220), Enum.Material.SmoothPlastic)
	K.part(m, "Shrimp", Vector3.new(4, 0.1, 1.6), cf * CFrame.new(3.5, 0.53, -0.8) * CFrame.Angles(0, 0.3, 0), Color3.fromRGB(255, 140, 110), Enum.Material.SmoothPlastic)
	for _, x in { -6, 6 } do
		K.part(m, "Post", Vector3.new(1, 1, 7), cf * CFrame.new(x, -0.2, 7.5), Color3.fromRGB(150, 150, 155), Enum.Material.Metal)
		local barrel = K.part(m, "Barrel", Vector3.new(3, 2.4, 2.4), cf * CFrame.new(x * 0.7, -0.9, 0) * CFrame.Angles(0, math.rad(90), 0), Color3.fromRGB(46, 92, 150), Enum.Material.SmoothPlastic)
		barrel.Shape = Enum.PartType.Cylinder
	end
	K.part(m, "Skiff", Vector3.new(4, 1.2, 9), cf * CFrame.new(11, -0.7, 1) * CFrame.Angles(0.1, 0.3, math.pi), Color3.fromRGB(250, 250, 250), Enum.Material.SmoothPlastic)
	K.part(m, "SkiffStripe", Vector3.new(4.05, 0.3, 9.05), cf * CFrame.new(11, -0.4, 1) * CFrame.Angles(0.1, 0.3, math.pi), RED, Enum.Material.SmoothPlastic)
	return m, board.Position.Y + 0.5 -- the painted face's top
end

local function runLouStuck(ctx: Ctx)
	local Lc = E.LouStuck
	local raft = ctx.raft
	local u = undoOf(ctx)
	local home = traderLou(raft)
	if home then
		u.lou = home
		u.louAt = home:GetPivot()
		awayFromBoat(home, true)
		home:PivotTo(home:GetPivot() + Vector3.new(0, -60, 0)) -- off his boat (TraderService.Near fails meanwhile)
	end
	local core = K.coreOf(raft)
	local at = K.ringSpot(raft, Lc.Ring)
	local float, top = buildBillboard(at, core)
	float.Parent = ctx.folder
	table.insert(ctx.parts, float)
	K.marker(ctx, at)
	local ok, lou = pcall(ActorService.Get, "Captain Lou")
	if not ok or typeof(lou) ~= "Instance" or not lou:IsA("Model") then
		ctx.done()
		return
	end
	lou.Name = "LouStuck"
	local root = lou:FindFirstChild("HumanoidRootPart")
	if root and root:IsA("BasePart") then
		root.Anchored = true
	end
	local hum = lou:FindFirstChildOfClass("Humanoid")
	if hum then
		hum.DisplayName = "Captain Lou"
		hum.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.Viewer
		hum.NameDisplayDistance = 70
	end
	stand(lou, face(Vector3.new(at.X, top + 3, at.Z), core), top)
	lou.Parent = ctx.folder
	table.insert(ctx.parts, lou)
	CampService.Pose(lou, "Wave")
	local head = lou:FindFirstChild("Head")
	local anchor: BasePart = if head and head:IsA("BasePart") then head elseif root and root:IsA("BasePart") then root else float.PrimaryPart :: BasePart
	iconBoard(anchor, "🆘", 3.2)
	local pr = K.prompt(anchor, "Help", Lc.HelpSeconds, 10) :: ProximityPrompt
	local helped = false
	pr.Triggered:Connect(function(player: Player)
		if helped or not K.canTake(ctx, player, anchor.Position, 14) then
			return
		end
		helped = true
		pr.Enabled = false
		local sign = anchor:FindFirstChild("EventIcon")
		if sign then
			sign:Destroy()
		end
		CampService.Pose(lou, "Cheer")
		bubble(anchor, "Thanks, kid!", 3)
		ctx.tell("Thanks", anchor.Position)
		K.give(ctx, player, Lc.Loot, anchor.Position)
		K.giveCrew(ctx, Lc.CrewLoot, anchor.Position)
		task.delay(3.5, function()
			ctx.done() -- he gets his skiff turned over and heads back to the swap boat
		end)
	end)
	while ctx.alive() do
		task.wait(1)
	end
end

-- Parade float --------------------------------------------------------------------------------------------------------

local BALLOON = {
	Color3.fromRGB(255, 80, 120), Color3.fromRGB(255, 205, 60), Color3.fromRGB(80, 200, 255),
	Color3.fromRGB(140, 230, 120), Color3.fromRGB(190, 120, 255), Color3.fromRGB(255, 150, 60),
}

-- The Shrimp Fest float round its deck-top middle; the front (-Z) faces the raft.
local function buildFloat(): Model
	local m = Instance.new("Model")
	m.Name = "ParadeFloat"
	local deck = K.part(m, "Deck", Vector3.new(30, 2, 18), CFrame.new(0, -1, 0), Color3.fromRGB(255, 130, 180), Enum.Material.SmoothPlastic, true)
	m.PrimaryPart = deck
	deck.PivotOffset = CFrame.new(0, 1, 0)
	K.part(m, "Skirt", Vector3.new(30.3, 0.8, 18.3), CFrame.new(0, -1.5, 0), Color3.fromRGB(255, 255, 255), Enum.Material.SmoothPlastic)
	K.part(m, "Trim", Vector3.new(30.4, 0.4, 18.4), CFrame.new(0, -0.1, 0), Color3.fromRGB(255, 215, 60), Enum.Material.SmoothPlastic)
	for _, x in { -11, 11 } do
		local pontoon = K.part(m, "Pontoon", Vector3.new(28, 3, 3), CFrame.new(0, -2.3, x * 0.6) * CFrame.Angles(0, 0, 0), Color3.fromRGB(60, 150, 230), Enum.Material.SmoothPlastic)
		pontoon.Shape = Enum.PartType.Cylinder
		pontoon.Size = Vector3.new(28, 3, 3)
	end
	-- the big flamingo (the raft decoration's Studio AI mesh, festival size) and two palms
	local F = (Config.RAFT_DECOR :: any).Flamingo
	local want = F.Size * (16 / F.Size.Y)
	local yaw = math.rad(F.Yaw or 0)
	meshPiece(m, "Flamingo", F.Mesh, F.Texture, F.Size, want, CFrame.new(0, want.Y / 2, 2) * CFrame.Angles(0, yaw, 0))
	local Pm = (Config.RAFT_DECOR :: any).PalmPot
	for _, x in { -12, 12 } do
		meshPiece(m, "Palm", Pm.Mesh, Pm.Texture, Pm.Size, Pm.Size * 1.3, CFrame.new(x, Pm.Size.Y * 0.65, 5.5))
	end
	-- string lights along the front, a speaker box, a ramp down to the water
	for i = 0, 9 do
		local bulb = K.part(m, "Bulb", Vector3.new(0.7, 0.7, 0.7), CFrame.new(-13.5 + i * 3, 0.6, -8.6), BALLOON[i % #BALLOON + 1], Enum.Material.Neon)
		bulb.Shape = Enum.PartType.Ball
	end
	K.part(m, "Speaker", Vector3.new(2.4, 3.2, 2), CFrame.new(-8, 1.6, 6.5), Color3.fromRGB(40, 40, 50), Enum.Material.SmoothPlastic, true)
	K.part(m, "SpeakerCone", Vector3.new(1.6, 1.6, 0.1), CFrame.new(-8, 2, 5.45), Color3.fromRGB(90, 90, 100), Enum.Material.SmoothPlastic)
	K.part(m, "Ramp", Vector3.new(5, 0.5, 9), CFrame.new(10, -1.5, -12.5) * CFrame.Angles(math.rad(-20), 0, 0), Color3.fromRGB(190, 140, 95), Enum.Material.WoodPlanks, true)
	-- confetti over the float
	local sky = K.part(m, "Confetti", Vector3.new(24, 1, 12), CFrame.new(0, 18, 0), Color3.new(1, 1, 1), Enum.Material.SmoothPlastic)
	sky.Transparency = 1
	local e = Instance.new("ParticleEmitter")
	e.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	e.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, BALLOON[1]), ColorSequenceKeypoint.new(0.33, BALLOON[2]),
		ColorSequenceKeypoint.new(0.66, BALLOON[3]), ColorSequenceKeypoint.new(1, BALLOON[4]),
	})
	e.LightEmission = 0.4
	e.Size = NumberSequence.new(0.45)
	e.Lifetime = NumberRange.new(3, 4)
	e.Speed = NumberRange.new(2, 4)
	e.RotSpeed = NumberRange.new(-200, 200)
	e.SpreadAngle = Vector2.new(40, 40)
	e.EmissionDirection = Enum.NormalId.Bottom
	e.Acceleration = Vector3.new(0, -3, 0)
	e.Rate = if workspace:GetAttribute("LiteMode") == true then 6 else 14
	e.Parent = sky
	return m
end

local function runParadeFloat(ctx: Ctx)
	local Pf = E.ParadeFloat
	local raft = ctx.raft
	local core = K.coreOf(raft)
	local dir = K.currentDirection()
	local stopFlat = stopSpot(raft, Vector3.new(-dir.Z, 0, dir.X), Pf.Stop)
	local stopAt = Vector3.new(stopFlat.X, SURFACE + 1.6, stopFlat.Z)
	local look = face(stopAt, core)
	local pass = passLine(core, stopAt, dir)
	local float = buildFloat()
	float:SetAttribute("RaftName", raft.Name)
	float:PivotTo(CFrame.new(stopAt - pass * Pf.From) * look.Rotation)
	float.Parent = ctx.folder
	table.insert(ctx.parts, float)
	local spot = K.marker(ctx, stopAt - pass * Pf.From)
	K.glide(float, float:GetPivot(), look, Pf.InSeconds, ctx.alive)
	if not ctx.alive() then
		return
	end
	spot.Position = stopAt + Vector3.new(0, 10, 0)
	-- balloons blow up, tied to the front rail and the deck; the front ones hang over the water toward the raft
	local left = 0
	local balloons: { BasePart } = {}
	for i = 1, Pf.Balloons do
		local front = i % 2 == 1
		local x = -12 + (i - 1) * (24 / math.max(1, Pf.Balloons - 1))
		local tie = look * CFrame.new(x, 0.4, if front then -8.8 else 2 + rng:NextNumber(-3, 3))
		local at = if front
			then tie * CFrame.new(rng:NextNumber(-1, 1), rng:NextNumber(4, 7), -rng:NextNumber(3, 7))
			else tie * CFrame.new(0, rng:NextNumber(8, 12), 0)
		local color = BALLOON[(i - 1) % #BALLOON + 1]
		local b = K.part(float, "Balloon", Vector3.new(2.6, 3, 2.6), CFrame.new(at.Position), color, Enum.Material.SmoothPlastic) :: Part
		b.Shape = Enum.PartType.Ball
		b.Size = Vector3.new(2.8, 2.8, 2.8)
		b.Reflectance = 0.12
		b.CanQuery = true
		local a0 = Instance.new("Attachment")
		a0.Position = Vector3.new(0, -1.4, 0)
		a0.Parent = b
		local a1 = Instance.new("Attachment")
		a1.Parent = float.PrimaryPart
		a1.WorldPosition = tie.Position
		local string_ = Instance.new("Beam")
		string_.Attachment0 = a0
		string_.Attachment1 = a1
		string_.Width0, string_.Width1 = 0.08, 0.08
		string_.FaceCamera = true
		string_.Color = ColorSequence.new(Color3.fromRGB(250, 250, 250))
		string_.Parent = b
		table.insert(balloons, b)
		left += 1
		local loot = Pf.BalloonLoot[(i - 1) % #Pf.BalloonLoot + 1]
		local pr = K.prompt(b, "Pop", 0, Pf.PopReach) :: ProximityPrompt
		local popped = false
		pr.Triggered:Connect(function(player: Player)
			if popped or not K.canTake(ctx, player, b.Position, Pf.PopReach + 4) then
				return
			end
			popped = true
			left -= 1
			ctx.tell("Pop", b.Position, b.Color)
			K.give(ctx, player, loot, b.Position)
			a1:Destroy()
			b:Destroy()
		end)
	end
	local stayUntil = os.clock() + math.max(15, ctx.seconds - Pf.InSeconds - Pf.LeaveSeconds - 1)
	while ctx.alive() and os.clock() < stayUntil and left > 0 do
		task.wait(0.5)
	end
	if not ctx.alive() then
		return
	end
	if left <= 0 then
		waitWhile(ctx, 3) -- every balloon popped: a last look, then it drifts on
	end
	for _, b in balloons do
		if b.Parent then
			ctx.tell("Pop", b.Position, b.Color) -- the rest float away
			b:Destroy()
		end
	end
	local here = float:GetPivot()
	K.glide(float, here, here + pass * Pf.From, Pf.LeaveSeconds, ctx.alive)
	ctx.done()
end

-- API (called through SeaEventsService) -------------------------------------------------------------------------------

function SeaEventsMoreService.CanRun(kind: string, raft: Model): boolean
	if kind == "DropGoneWrong" then
		return SupplyDropService.Current() == nil
	elseif kind == "LouStuck" then
		return traderLou(raft) ~= nil
	elseif kind == "TollBoat" then
		return (Config.MUTANTS :: any).Enabled == true
	end
	return KINDS[kind] ~= nil
end

function SeaEventsMoreService.Seconds(kind: string): number
	local c = E[kind]
	return if c and typeof(c.Seconds) == "number" then c.Seconds else 60
end

function SeaEventsMoreService.LogText(kind: string): string?
	return KINDS[kind]
end

-- The flyover waits for dusk, the town lights for night; never longer than a day (a place without the day cycle).
function SeaEventsMoreService.WaitForStart(kind: string, alive: () -> boolean)
	if kind ~= "LightFlyover" and kind ~= "PowerBack" then
		return
	end
	local giveUp = os.clock() + Config.DAY_SECONDS
	while alive() and os.clock() < giveUp do
		local night = workspace:GetAttribute("IsNight") == true
		if kind == "PowerBack" and night then
			return
		elseif kind == "LightFlyover" and (night or Lighting.ClockTime >= E.LightFlyover.DuskClock) then
			return
		end
		task.wait(1)
	end
end

function SeaEventsMoreService.Run(ctx: Ctx)
	local kind = ctx.kind
	if kind == "DropGoneWrong" then
		runDropGoneWrong(ctx)
	elseif kind == "TollBoat" then
		runTollBoat(ctx)
	elseif kind == "LightFlyover" then
		runLightFlyover(ctx)
	elseif kind == "Waterspout" then
		runWaterspout(ctx)
	elseif kind == "PowerBack" then
		runPowerBack(ctx)
	elseif kind == "LouStuck" then
		runLouStuck(ctx)
	elseif kind == "ParadeFloat" then
		runParadeFloat(ctx)
	end
end

-- Undo what the run left outside its own parts (SeaEventsService destroys ctx.parts after this).
function SeaEventsMoreService.Cleanup(ctx: Ctx)
	local u = undo[ctx]
	undo[ctx] = nil
	if not u then
		return
	end
	if u.conn then
		u.conn:Disconnect()
	end
	if u.group then
		MutantService.Clear(u.group)
	end
	if u.lou and u.louAt and u.lou.Parent then
		u.lou:PivotTo(u.louAt) -- Lou is back behind his counter
		awayFromBoat(u.lou, false)
	end
	if u.crate and SupplyDropService.Current() == u.crate then
		SupplyDropService.Clear() -- the blown-off crate sinks with the event
	end
end

function SeaEventsMoreService.Init()
	local list = {}
	for kind in KINDS do
		table.insert(list, kind)
	end
	SeaEventsService.Extend(list, SeaEventsMoreService)
end

function SeaEventsMoreService.Start() end

return SeaEventsMoreService
