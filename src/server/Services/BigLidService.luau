--!strict
-- Big Lid, the chest mimic boss on the Lucky Gull wreck (story.md §4b "Big Lid"; map.md "Map.Act1.Wreck"; Config
-- BIG_LID). One wreck and one Big Lid per crew raft, out at sea south of that crew's town (Bearing/Distance).
--
-- The wreck: a clone of the shared place's TreasureWreck template (ReplicatedStorage.MapTemplates, tag
-- TreasureWreck), turned so its front faces the town; its look-only BigLid model is swapped for ours (the jointed look,
-- BigLid.client) at the same spot, the gold piles are its WreckLoot markers. No template (a test place): a small
-- wreck deck built here (C.Fallback).
--
-- The fight (the server decides every hit; the client only shows):
--   Sleep  - a normal chest, nothing moves. A crew player within WakeRange of the gold (or the chest) wakes it: the
--            crew sees the intro cutscene; NoticeDelay seconds in, the lid bursts open (State "Fight").
--   Moves  - every attack puts a red circle (or fan) on the deck that fills up for Tell seconds, then lands:
--            Snap (bites at a player, one near the gold first), Coins (spits coins that land on circles, small
--            knockback), Slam (hops and slams down round itself; jump to dodge), Tongue (a sweep in front; jump it).
--            Phases at C.Phases[i].At of its health: faster, and one new move each.
--   Window - after each attack the lid stays up and the keyhole (tag BossWeakSpot, attribute Open) glows for
--            OpenSeconds: hit it. A hit anywhere else on the chest bonks off (spark + clunk on the client).
--   Between attacks it peeks, burps coins or sulks (attribute Mood), never stands still.
--   Win    - health 0: dizzy stars, the loot bursts out to each fighter, Ship's Log line, raft Beat_BigLid (run goal,
--            trophy by TrophyService). Lose: nobody of the crew left in the lair for LeaveGrace s: it shuts, full health,
--            and can be woken again after RetrySeconds. Never hurts a player whose attribute Dodging is true.
--   It never leaves its spot: nothing outside LeashRange is hit or chased.
--
-- Replicated: workspace.BigLids.<raft name> (Folder) holds "Wreck" and the boss Model "BigLid" (tag BossBar):
--   attributes BossName, Health, MaxHealth, Difficulty, RaftName, BossActive, State ("Sleep"|"Fight"|"Won"), Phase,
--   Home (CFrame: bottom middle of the chest, -Z front), Move ("Idle"|"Snap"|"Coins"|"Slam"|"Tongue"|"Open"),
--   MoveAt (server time it started), MoveTell (seconds), MoveTo (Vector3), Mood ("Peek"|"Burp"|"Sulk"|"Roar"), MoodAt.
--   Parts "Body" (invisible box) and "Keyhole" (weak spot). Telegraph parts "Tell" / "TellFill" (attributes Start,
--   Length, Grow, FullSize, Base: the client fills them up).
-- Remotes.BigLid: client -> server "Hit". Server -> client "Hit" ok, reason; "Bonk" at; "Push" velocity;
--   "Coins" from, spots, landAt; "Loot" at, reward; "Won" line.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Places = require(Shared:WaitForChild("Places"))
local BossVoices = require(Shared:WaitForChild("BossVoices"))
local Shape = require(Shared:WaitForChild("BigLidShape"))

local Services = script.Parent
local RaftService = require(Services:WaitForChild("RaftService"))
local InventoryService = require(Services:WaitForChild("InventoryService"))
local ShipsLogService = require(Services:WaitForChild("ShipsLogService"))
local CutsceneService = require(Services:WaitForChild("CutsceneService"))
local HitMarkerService = require(Services:WaitForChild("HitMarkerService"))
local GearService = require(Services:WaitForChild("GearService"))
local ShotNow = require((Services.Parent :: Instance):WaitForChild("ShotNow")) -- shooters (GunService)
local BossVoiceService = require(Services:WaitForChild("BossVoiceService"))

local BigLidService = {}

local C = Config.BIG_LID
local RED = Color3.fromRGB(255, 45, 35)
local KEY_ON = Color3.fromRGB(255, 120, 255)
local KEY_OFF = Color3.fromRGB(90, 40, 120)

type Lid = {
	raft: Model,
	folder: Folder,
	model: Model,
	body: Part,
	keyhole: Part,
	home: CFrame,
	gold: { Vector3 },
	state: string,
	health: number,
	maxHealth: number,
	phase: number,
	busy: boolean,
	openUntil: number,
	nextAttack: number,
	emptySince: number?,
	retryAt: number,
	waking: boolean,
	saidLow: boolean,
	tells: { BasePart },
	token: number,
}

local root: Folder
local remote: RemoteEvent
local lids: { [Model]: Lid } = {}
local lastHit: { [Player]: number } = {}

local function now(): number
	return workspace:GetServerTimeNow()
end

local function flat(v: Vector3): Vector3
	return Vector3.new(v.X, 0, v.Z)
end

local function aliveRoot(player: Player): (BasePart?, Humanoid?)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local r = character and character:FindFirstChild("HumanoidRootPart")
	if humanoid and humanoid.Health > 0 and r and r:IsA("BasePart") then
		return r, humanoid
	end
	return nil, nil
end

-- Crew of this raft, alive, inside the lair.
local function fighters(lid: Lid): { Player }
	local list = {}
	local at = flat(lid.home.Position)
	for _, p in Players:GetPlayers() do
		if RaftService.GetPlayRaft(p) == lid.raft then
			local r = aliveRoot(p)
			if r and (flat(r.Position) - at).Magnitude <= C.LeashRange then
				table.insert(list, p)
			end
		end
	end
	return list
end

local function say(lid: Lid, moment: string)
	BossVoiceService.Say("BigLid", moment, lid.body)
end

local function part(parent: Instance, name: string, size: Vector3, cf: CFrame, color: Color3, material: Enum.Material?, shape: Enum.PartType?): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = material or Enum.Material.SmoothPlastic
	if shape then
		p.Shape = shape
	end
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = parent
	return p
end

-- The wreck --------------------------------------------------------------------------------------------------------

local function wreckTemplate(): Model?
	local templates = ReplicatedStorage:FindFirstChild("MapTemplates")
	if not templates then
		return nil
	end
	for _, m in CollectionService:GetTagged("TreasureWreck") do
		if m:IsA("Model") and m:IsDescendantOf(templates) and m:GetAttribute("Act") == 1 then
			return m
		end
	end
	return nil
end

-- Clone of the shared place's wreck, its front (-Z) turned to `face`. Returns the model, the chest's home, the gold.
local function placeTemplate(t: Model, spot: Vector3, face: Vector3): (Model, CFrame, { Vector3 })
	local clone = t:Clone()
	local old = clone:FindFirstChild("BigLid", true)
	-- Turn round the old chest (the bounding box also holds the Anchor at the raft core, far from the boat).
	local cf = clone:GetBoundingBox()
	local centre = cf.Position
	local oldBody: Instance? = nil
	if old and old:IsA("Model") then
		oldBody = old:FindFirstChild("Body") or old.PrimaryPart
	end
	if oldBody and oldBody:IsA("BasePart") then
		centre = oldBody.Position
	end
	local yaw = if face.Magnitude > 0.5 then CFrame.lookAt(Vector3.zero, face.Unit) else CFrame.identity
	local move = CFrame.new(spot.X, centre.Y, spot.Z) * yaw * CFrame.new(centre):Inverse()
	clone:PivotTo(move * clone:GetPivot())
	-- Where its chest was: our Big Lid sits there (bottom on the deck, facing the way the old one did).
	local home: CFrame? = nil
	if old and old:IsA("Model") then
		local body = old:FindFirstChild("Body")
		local b: BasePart? = if body and body:IsA("BasePart") then body else old.PrimaryPart
		if b then
			local bottom = b.Position - Vector3.new(0, b.Size.Y / 2, 0)
			local look = flat(b.CFrame.LookVector)
			home = CFrame.lookAt(bottom, bottom + (if look.Magnitude > 0.1 then look.Unit else flat(face).Unit))
		end
	end
	local gold: { Vector3 } = {}
	for _, d in clone:GetDescendants() do
		if d:IsA("BasePart") then
			if CollectionService:HasTag(d, "WreckLoot") or string.match(d.Name, "^WreckLoot") then
				table.insert(gold, d.Position)
			elseif not home and CollectionService:HasTag(d, "BossSpawn") then
				home = CFrame.lookAt(d.Position, d.Position + face)
			end
		end
	end
	if old then
		old:Destroy()
	end
	-- The clone is the live world now: drop its template tags (other code looks some of them up) and any script.
	for _, d in clone:GetDescendants() do
		for _, tag in CollectionService:GetTags(d) do
			CollectionService:RemoveTag(d, tag)
		end
		if d:IsA("LuaSourceContainer") then
			d:Destroy()
		end
	end
	for _, tag in CollectionService:GetTags(clone) do
		CollectionService:RemoveTag(clone, tag)
	end
	clone.Name = "Wreck"
	local fallbackHome = CFrame.lookAt(Vector3.new(spot.X, cf.Position.Y, spot.Z), Vector3.new(spot.X, cf.Position.Y, spot.Z) + face)
	return clone, home or fallbackHome, gold
end

-- No template (test place): a small half-sunk crew boat deck, gold piles in front of the chest, a ramp up from the sea.
local function buildFallback(spot: Vector3, face: Vector3): (Model, CFrame, { Vector3 })
	local m = Instance.new("Model")
	m.Name = "Wreck"
	local deckY = Config.RAFT_DECK_Y + 3
	local base = CFrame.lookAt(Vector3.new(spot.X, deckY, spot.Z), Vector3.new(spot.X, deckY, spot.Z) + face)
	local WOOD = Color3.fromRGB(196, 140, 86)
	local HULL = Color3.fromRGB(225, 72, 58)
	local WHITE = Color3.fromRGB(245, 245, 235)
	local GOLD = Color3.fromRGB(255, 200, 40)
	part(m, "Deck", Vector3.new(34, 1, 56), base * CFrame.new(0, -0.5, 0), WOOD, Enum.Material.WoodPlanks)
	part(m, "Hull", Vector3.new(36, 6, 58), base * CFrame.new(0, -4.1, 0), HULL, Enum.Material.SmoothPlastic)
	local stripe = part(m, "Stripe", Vector3.new(36.4, 1.2, 58.4), base * CFrame.new(0, -2.2, 0), WHITE)
	stripe.CanCollide = false
	part(m, "Bow", Vector3.new(34, 6, 10), base * CFrame.new(0, -3.6, 32) * CFrame.Angles(math.rad(-20), 0, 0), HULL)
	-- low rails with gaps (room to walk on and off; the side ramps land in the gap at z -17..-5)
	for _, x in { -16.5, 16.5 } do
		for _, z in { -22, 0, 14 } do
			part(m, "Rail", Vector3.new(0.6, 2.4, 10), base * CFrame.new(x, 1.2, z), WHITE)
		end
	end
	-- wheelhouse at the back (+Z), out of the fight circle
	part(m, "Wheelhouse", Vector3.new(14, 8, 9), base * CFrame.new(0, 4, 22), WHITE)
	part(m, "Roof", Vector3.new(16, 1, 11), base * CFrame.new(0, 8.5, 22), Color3.fromRGB(60, 140, 230))
	local name = part(m, "NamePlate", Vector3.new(10, 1.6, 0.3), base * CFrame.new(0, 6, 17.4), Color3.fromRGB(40, 90, 170))
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Back
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 40
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Text = "LUCKY GULL"
	label.TextScaled = true
	label.Font = Enum.Font.FredokaOne
	label.TextColor3 = WHITE
	label.Parent = gui
	gui.Parent = name
	-- a ramp from the sea up onto the deck at the front, and one each side
	for _, r in { { 0, -33, 0 }, { -21, -11, 90 }, { 21, -11, -90 } } do
		local ramp = Instance.new("WedgePart")
		ramp.Name = "Ramp"
		ramp.Anchored = true
		ramp.Size = Vector3.new(8, 4.2, 10)
		ramp.Color = WOOD
		ramp.Material = Enum.Material.WoodPlanks
		ramp.CFrame = base * CFrame.new(r[1], -2.6, r[2]) * CFrame.Angles(0, math.rad(r[3]), 0)
		ramp.Parent = m
	end
	-- barrels and a crate by the rails
	for _, b in { { -12, 14 }, { 13, 10 }, { -13, -18 } } do
		part(m, "Barrel", Vector3.new(3.4, 2.6, 2.6), base * CFrame.new(b[1], 1.7, b[2]) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(70, 130, 200), nil, Enum.PartType.Cylinder)
	end
	-- gold piles in front of the chest
	local gold: { Vector3 } = {}
	for i, g in { { -8, -6 }, { 7, -9 }, { 0, -15 } } do
		local at = base * CFrame.new(g[1], 0, g[2])
		local pile = part(m, "GoldPile" .. i, Vector3.new(4.5, 1.8, 4.5), at * CFrame.new(0, 0.6, 0), GOLD, Enum.Material.Metal, Enum.PartType.Ball)
		pile.CanCollide = false
		for k = 1, 3 do
			local c = part(m, "Coin", Vector3.new(0.25, 1.1, 1.1), at * CFrame.new(math.cos(k * 2.1) * 2.4, 0.15, math.sin(k * 2.1) * 2.4) * CFrame.Angles(0, k, math.rad(80)), GOLD, Enum.Material.Metal, Enum.PartType.Cylinder)
			c.CanCollide = false
		end
		local light = Instance.new("PointLight")
		light.Color = GOLD
		light.Range = 10
		light.Brightness = 1.2
		light.Parent = pile
		table.insert(gold, at.Position)
	end
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") then
			d.CastShadow = d.Size.Magnitude > 6
		end
	end
	return m, base * CFrame.new(0, 0, 6), gold
end

-- The boss ---------------------------------------------------------------------------------------------------------

local function setKeyhole(lid: Lid, open: boolean)
	lid.keyhole:SetAttribute("Open", open)
	lid.keyhole.Color = if open then KEY_ON else KEY_OFF
	local light = lid.keyhole:FindFirstChildOfClass("PointLight")
	if light then
		light.Enabled = open
	end
end

local function setMove(lid: Lid, move: string, tell: number?, to: Vector3?)
	lid.model:SetAttribute("Move", move)
	lid.model:SetAttribute("MoveAt", now())
	lid.model:SetAttribute("MoveTell", tell or 0)
	if to then
		lid.model:SetAttribute("MoveTo", to)
	end
end

local function setMood(lid: Lid, mood: string)
	lid.model:SetAttribute("Mood", mood)
	lid.model:SetAttribute("MoodAt", now())
end

local function setState(lid: Lid, state: string)
	lid.state = state
	lid.model:SetAttribute("State", state)
	lid.model:SetAttribute("Health", lid.health)
	lid.model:SetAttribute("MaxHealth", lid.maxHealth)
	lid.model:SetAttribute("BossActive", if state == "Fight" then true else nil)
end

local function clearTells(lid: Lid)
	for _, t in lid.tells do
		t:Destroy()
	end
	table.clear(lid.tells)
end

-- A red warning that fills up: a flat circle (radius) at `at`, or a strip from `base` out along its -Z (length).
local function tellCircle(lid: Lid, at: Vector3, radius: number, seconds: number)
	local flatUp = CFrame.Angles(0, 0, math.pi / 2)
	local ring = part(lid.model, "Tell", Vector3.new(0.2, radius * 2, radius * 2), CFrame.new(at + Vector3.new(0, 0.15, 0)) * flatUp, RED, Enum.Material.Neon, Enum.PartType.Cylinder)
	ring.Transparency = 0.7
	ring.CanCollide, ring.CanQuery, ring.CanTouch, ring.CastShadow = false, false, false, false
	local fill = part(ring, "TellFill", Vector3.new(0.25, 0.4, 0.4), ring.CFrame, RED, Enum.Material.Neon, Enum.PartType.Cylinder)
	fill.Transparency = 0.35
	fill.CanCollide, fill.CanQuery, fill.CanTouch, fill.CastShadow = false, false, false, false
	fill:SetAttribute("Grow", "Circle")
	fill:SetAttribute("Start", now())
	fill:SetAttribute("Length", seconds)
	fill:SetAttribute("FullSize", Vector3.new(0.25, radius * 2, radius * 2))
	table.insert(lid.tells, ring)
end

local function tellStrip(lid: Lid, base: CFrame, width: number, length: number, seconds: number)
	local strip = part(lid.model, "Tell", Vector3.new(width, 0.2, length), base * CFrame.new(0, 0.15, -length / 2), RED, Enum.Material.Neon)
	strip.Transparency = 0.7
	strip.CanCollide, strip.CanQuery, strip.CanTouch, strip.CastShadow = false, false, false, false
	local fill = part(strip, "TellFill", Vector3.new(width, 0.25, 0.4), base * CFrame.new(0, 0.15, -0.2), RED, Enum.Material.Neon)
	fill.Transparency = 0.35
	fill.CanCollide, fill.CanQuery, fill.CanTouch, fill.CastShadow = false, false, false, false
	fill:SetAttribute("Grow", "Strip")
	fill:SetAttribute("Start", now())
	fill:SetAttribute("Length", seconds)
	fill:SetAttribute("FullSize", Vector3.new(width, 0.25, length))
	fill:SetAttribute("Base", base * CFrame.new(0, 0.15, 0))
	table.insert(lid.tells, strip)
end

local function speed(lid: Lid): number
	local ph = C.Phases[lid.phase] or C.Phases[1]
	return ph.Speed
end

local function tellTime(lid: Lid, base: number): number
	return math.max(C.MinTell, base * speed(lid))
end

-- Still the same fight (not reset, won or moved to a new phase since `token`)?
local function live(lid: Lid, token: number): boolean
	return lid.token == token and lid.state == "Fight" and lid.model.Parent ~= nil
end

local function hurt(lid: Lid, p: Player, hum: Humanoid, amount: number)
	if p:GetAttribute("Dodging") == true then
		return -- a dodge roll's i-frames
	end
	local was = hum.Health
	GearService.Hurt(hum, amount)
	if was > 0 and hum.Health <= 0 then
		say(lid, "PlayerDown")
	end
end

local function push(p: Player, from: Vector3, power: number, up: number)
	local r = aliveRoot(p)
	if not r or p:GetAttribute("Dodging") == true then
		return
	end
	local d = flat(r.Position - from)
	d = if d.Magnitude > 0.1 then d.Unit else Vector3.xAxis
	remote:FireClient(p, "Push", d * power + Vector3.new(0, up, 0))
end

local function groundOf(lid: Lid, r: BasePart): Vector3
	-- the deck under a player (never far below the chest's deck: a swimmer is hit at the deck's height)
	return Vector3.new(r.Position.X, math.max(r.Position.Y - 3, lid.home.Position.Y - 6), r.Position.Z)
end

local function onGround(hum: Humanoid): boolean
	return hum.FloorMaterial ~= Enum.Material.Air
end

-- Who to bite: someone near the gold first, else anyone in the lair.
local function pickTarget(lid: Lid, list: { Player }): Player
	local nearGold = {}
	for _, p in list do
		local r = aliveRoot(p)
		if r then
			for _, g in lid.gold do
				if (flat(r.Position) - flat(g)).Magnitude <= C.WakeRange then
					table.insert(nearGold, p)
					break
				end
			end
		end
	end
	local from = if #nearGold > 0 then nearGold else list
	return from[math.random(1, #from)]
end

local function snap(lid: Lid, token: number, target: Player)
	local r = aliveRoot(target)
	if not r then
		return
	end
	local S = C.Snap
	local home = lid.home.Position
	local spot = groundOf(lid, r)
	local d = flat(spot - home)
	local at = if d.Magnitude > S.Reach then home + d.Unit * S.Reach + Vector3.new(0, spot.Y - home.Y, 0) else spot
	local tell = tellTime(lid, S.Tell)
	say(lid, "Attack")
	setMove(lid, "Snap", tell, at)
	tellCircle(lid, at, S.Radius, tell)
	task.wait(tell)
	if not live(lid, token) then
		return
	end
	clearTells(lid)
	for _, p in fighters(lid) do
		local pr, hum = aliveRoot(p)
		if pr and hum and (flat(pr.Position) - flat(at)).Magnitude <= S.Radius and math.abs(pr.Position.Y - at.Y) < 8 then
			hurt(lid, p, hum, S.Damage)
			push(p, at, 30, 22)
		end
	end
end

local function coins(lid: Lid, token: number, list: { Player })
	local K = C.Coins
	local n = if lid.phase >= 3 then K.CountAngry else K.Count
	local home = lid.home
	local spots: { Vector3 } = {}
	for _, p in list do -- one coin lands on each player (at most n)
		local r = aliveRoot(p)
		if r and #spots < n then
			table.insert(spots, groundOf(lid, r))
		end
	end
	while #spots < n do -- the rest around the front of the chest
		local a = math.rad(math.random(-80, 80))
		local dist = 6 + math.random() * (K.Spread - 6)
		local at = home * CFrame.new(math.sin(a) * dist, 0, -math.cos(a) * dist)
		table.insert(spots, at.Position)
	end
	local tell = tellTime(lid, K.Tell)
	say(lid, "Attack")
	setMove(lid, "Coins", tell, spots[1])
	for _, s in spots do
		tellCircle(lid, s, K.Radius, tell)
	end
	local mouth = (home * CFrame.new(Shape.Mouth)).Position
	for _, p in list do
		remote:FireClient(p, "Coins", mouth, spots, now() + tell)
	end
	task.wait(tell)
	if not live(lid, token) then
		return
	end
	clearTells(lid)
	for _, p in fighters(lid) do
		local pr, hum = aliveRoot(p)
		if pr and hum then
			for _, s in spots do
				if (flat(pr.Position) - flat(s)).Magnitude <= K.Radius and math.abs(pr.Position.Y - s.Y) < 8 then
					hurt(lid, p, hum, K.Damage)
					push(p, s, K.Push, 18)
					break
				end
			end
		end
	end
end

local function slam(lid: Lid, token: number)
	local S = C.Slam
	local at = lid.home.Position
	local tell = tellTime(lid, S.Tell)
	say(lid, "Attack")
	setMove(lid, "Slam", tell, at)
	tellCircle(lid, at, S.Radius, tell)
	task.wait(tell)
	if not live(lid, token) then
		return
	end
	clearTells(lid)
	for _, p in fighters(lid) do
		local pr, hum = aliveRoot(p)
		if pr and hum and onGround(hum) and (flat(pr.Position) - flat(at)).Magnitude <= S.Radius and math.abs(pr.Position.Y - at.Y) < 8 then
			hurt(lid, p, hum, S.Damage)
			push(p, at, S.Push, 26)
		end
	end
end

local function tongue(lid: Lid, token: number, target: Player)
	local T = C.Tongue
	local r = aliveRoot(target)
	local home = lid.home
	local dir = if r then flat(r.Position - home.Position) else flat(home.LookVector)
	dir = if dir.Magnitude > 0.5 then dir.Unit else flat(home.LookVector).Unit
	local tell = tellTime(lid, T.Tell)
	say(lid, "Attack")
	local from = home.Position + dir * (Shape.BodySize.Z / 2)
	setMove(lid, "Tongue", tell, from + dir * T.Length)
	-- a fan of red strips across the arc
	local half = math.rad(T.Arc / 2)
	for i = -2, 2 do
		local a = half * i / 2
		local d = CFrame.fromAxisAngle(Vector3.yAxis, a):VectorToWorldSpace(dir)
		tellStrip(lid, CFrame.lookAt(from, from + d), 3, T.Length, tell)
	end
	task.wait(tell)
	if not live(lid, token) then
		return
	end
	clearTells(lid)
	for _, p in fighters(lid) do
		local pr, hum = aliveRoot(p)
		if pr and hum and onGround(hum) then
			local v = flat(pr.Position - from)
			local inArc = v.Magnitude <= T.Length and (v.Magnitude < 2 or v.Unit:Dot(dir) >= math.cos(half))
			if inArc and math.abs(pr.Position.Y - from.Y) < 8 then
				hurt(lid, p, hum, T.Damage)
				push(p, from, T.Push, 20)
			end
		end
	end
end

local MOODS = { "Peek", "Burp", "Sulk" }

-- One attack, then the keyhole window, then a mood until the next attack.
local function attack(lid: Lid, list: { Player })
	local token = lid.token
	lid.busy = true
	local moves = (C.Phases[lid.phase] or C.Phases[1]).Moves
	local move = moves[math.random(1, #moves)]
	local target = pickTarget(lid, list)
	if move == "Snap" then
		snap(lid, token, target)
	elseif move == "Coins" then
		coins(lid, token, list)
	elseif move == "Slam" then
		slam(lid, token)
	else
		tongue(lid, token, target)
	end
	if not live(lid, token) then
		return
	end
	-- The lid stays up: the keyhole glows. Hit it!
	local open = math.max(C.MinOpen, C.OpenSeconds * speed(lid))
	setMove(lid, "Open", open)
	lid.openUntil = os.clock() + open
	setKeyhole(lid, true)
	task.wait(open)
	if not live(lid, token) then
		return
	end
	setKeyhole(lid, false)
	setMove(lid, "Idle")
	setMood(lid, MOODS[math.random(1, #MOODS)])
	lid.nextAttack = os.clock() + C.Gap * speed(lid)
	lid.busy = false
end

local function reset(lid: Lid)
	lid.token += 1
	lid.busy = false
	clearTells(lid)
	setKeyhole(lid, false)
	lid.health = lid.maxHealth
	lid.phase = 1
	lid.saidLow = false
	lid.emptySince = nil
	lid.model:SetAttribute("Phase", 1)
	setMove(lid, "Idle")
	setState(lid, "Sleep")
	lid.retryAt = os.clock() + C.RetrySeconds
end

local function win(lid: Lid)
	local players = fighters(lid)
	lid.token += 1
	lid.busy = false
	clearTells(lid)
	setKeyhole(lid, false)
	setMove(lid, "Idle")
	setState(lid, "Won")
	lid.model:SetAttribute("Phase", nil)
	lid.raft:SetAttribute("Beat_BigLid", true) -- run goal + trophy (Config.RUN_GOAL_BOSSES, BOSS_TROPHY)
	say(lid, "Beaten")
	local burst = (lid.home * CFrame.new(Shape.Mouth)).Position + Vector3.new(0, 2, 0)
	for _, p in players do
		for item, n in C.Reward do
			InventoryService.Add(p, item, n)
		end
		ShipsLogService.AddEntry(p, C.LogEntry)
		remote:FireClient(p, "Loot", burst, C.Reward)
		remote:FireClient(p, "Won", C.WinLine)
	end
end

local function phaseUp(lid: Lid, phase: number)
	lid.phase = phase
	lid.token += 1 -- the attack in flight stops; its circles go
	lid.busy = false
	clearTells(lid)
	setKeyhole(lid, false)
	lid.model:SetAttribute("Phase", phase)
	setMove(lid, "Idle")
	setMood(lid, "Roar")
	say(lid, "Attack")
	lid.nextAttack = os.clock() + C.PhasePause
end

local function fightLoop(lid: Lid)
	while lid.state == "Fight" and lid.model.Parent do
		local list = fighters(lid)
		local t = os.clock()
		if #list == 0 then
			lid.emptySince = lid.emptySince or t
			if t - (lid.emptySince :: number) >= C.LeaveGrace then
				reset(lid)
				return
			end
		else
			lid.emptySince = nil
			if not lid.busy and t >= lid.nextAttack then
				task.spawn(attack, lid, list)
			end
		end
		task.wait(0.15)
	end
end

local function wake(lid: Lid, by: Player)
	if lid.state ~= "Sleep" or lid.waking or os.clock() < lid.retryAt then
		return
	end
	lid.waking = true
	local crew = fighters(lid)
	lid.maxHealth = C.HpPerPlayer * math.clamp(#crew, 1, Config.CREW_SIZE)
	lid.health = lid.maxHealth
	lid.phase = 1
	lid.saidLow = false
	lid.model:SetAttribute("Phase", 1)
	CutsceneService.PlayForCrew(by, C.IntroCutscene, lid.home)
	task.delay(C.NoticeDelay, function()
		lid.waking = false
		if not lid.model.Parent or lid.state ~= "Sleep" then
			return
		end
		lid.token += 1
		lid.busy = false
		lid.nextAttack = os.clock() + C.FirstAttackDelay
		setState(lid, "Fight")
		setMood(lid, "Roar")
		say(lid, "Wake")
		task.spawn(fightLoop, lid)
	end)
end

local function build(raft: Model): Lid?
	local x, z = raft:GetAttribute("OriginX"), raft:GetAttribute("OriginZ")
	if typeof(x) ~= "number" or typeof(z) ~= "number" then
		return nil
	end
	local town = Places.TownOf(raft) or Vector3.new(x, 0, z)
	local spot = town + Places.Offset(C.Bearing, C.Distance * Config.MAP_SPREAD)
	local face = flat(town - spot)
	face = if face.Magnitude > 1 then face.Unit else Vector3.zAxis
	local wreck: Model, home: CFrame, gold: { Vector3 }
	local t = wreckTemplate()
	if t then
		wreck, home, gold = placeTemplate(t, spot, face)
	elseif C.Fallback then
		wreck, home, gold = buildFallback(spot, face)
	else
		return nil
	end
	local folder = Instance.new("Folder")
	folder.Name = raft.Name
	wreck.Parent = folder

	local model = Instance.new("Model")
	model.Name = "BigLid"
	-- body + keyhole stream in together, so the client always has both ("Big Lid's model sometimes wasn't drawn")
	model.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
	-- The invisible chest box: it blocks you (walk round it), takes clicks; the look is drawn by BigLid.client.
	local body = part(model, "Body", Shape.BodySize, home * CFrame.new(Shape.BodyCentre), Color3.fromRGB(150, 100, 60))
	body.Transparency = 1
	body.CanTouch = false
	local keyhole = part(model, "Keyhole", Vector3.new(1.6, 2.2, 0.5), home * CFrame.new(Shape.Keyhole), KEY_OFF, Enum.Material.Neon)
	keyhole.CanCollide = false
	keyhole.CanTouch = false
	keyhole:SetAttribute("Index", 1)
	CollectionService:AddTag(keyhole, "BossWeakSpot")
	local light = Instance.new("PointLight")
	light.Color = KEY_ON
	light.Range = 16
	light.Brightness = 3
	light.Enabled = false
	light.Parent = keyhole
	model.PrimaryPart = body
	model:SetAttribute("BossName", C.Name)
	model:SetAttribute("Difficulty", C.Difficulty)
	model:SetAttribute("RaftName", raft.Name)
	model:SetAttribute("Home", home)
	model:SetAttribute("Phase", 1)
	model.Parent = folder
	CollectionService:AddTag(model, "BossBar")
	folder.Parent = root

	local lid: Lid = {
		raft = raft,
		folder = folder,
		model = model,
		body = body,
		keyhole = keyhole,
		home = home,
		gold = gold,
		state = "Sleep",
		health = C.HpPerPlayer,
		maxHealth = C.HpPerPlayer,
		phase = 1,
		busy = false,
		openUntil = 0,
		nextAttack = 0,
		emptySince = nil,
		retryAt = 0,
		waking = false,
		saidLow = false,
		tells = {},
		token = 0,
	}
	setKeyhole(lid, false)
	setMove(lid, "Idle")
	setState(lid, "Sleep")
	return lid
end

local function drop(raft: Model)
	local lid = lids[raft]
	if lid then
		lid.token += 1
		lid.state = "Gone"
		lid.folder:Destroy()
		lids[raft] = nil
	end
end

local function ensure(raft: Model)
	if lids[raft] or not raft.Parent then
		return
	end
	local flag = C.AfterFlag
	if typeof(flag) == "string" and raft:GetAttribute(flag) ~= true then
		return -- not happened yet for this crew (Config AfterFlag)
	end
	local ok, lid = pcall(build, raft)
	if not ok then
		warn("[BigLidService] build failed", lid)
	elseif lid then
		lids[raft] = lid
	end
end

-- Hits ---------------------------------------------------------------------------------------------------------------

local function onRequest(player: Player, action: any)
	if action ~= "Hit" then
		return
	end
	local raft = RaftService.GetPlayRaft(player)
	local lid = raft and lids[raft]
	if not lid or lid.state ~= "Fight" then
		return
	end
	local gun = ShotNow.Gun(player) -- a shooter's shot on the keyhole: GunService checked range, sight and cooldown
	local t = os.clock()
	if not gun and t - (lastHit[player] or 0) < C.HitCooldown then
		return
	end
	if not gun then
		lastHit[player] = t
	end
	local r = aliveRoot(player)
	if not r then
		return
	end
	local open = lid.keyhole:GetAttribute("Open") == true
	if gun and not open then
		return -- a shot at the closed keyhole does nothing (no bonk from afar)
	end
	if open and (gun or (r.Position - lid.keyhole.Position).Magnitude <= C.HitRange) then
		local damage = GearService.Damage(player, C.HitDamage, "Boss")
		lid.health = math.max(0, lid.health - damage)
		lid.model:SetAttribute("Health", lid.health)
		HitMarkerService.Show(player, lid.keyhole.Position, damage)
		remote:FireClient(player, "Hit", true, "hit")
		if lid.health <= 0 then
			win(lid)
			return
		end
		local share = lid.health / math.max(1, lid.maxHealth)
		local want = lid.phase
		for i, ph in C.Phases do
			if i > lid.phase and share <= ph.At then
				want = i
			end
		end
		if want > lid.phase then
			phaseUp(lid, want)
		elseif not lid.saidLow and share <= BossVoices.LowShare then
			lid.saidLow = true
			say(lid, "Low")
		else
			say(lid, "Hurt")
		end
	elseif (r.Position - lid.body.Position).Magnitude <= C.BonkRange then
		-- Clunk: the nearest point of the chest box to the hitter, a spark there for the crew.
		local rel = lid.body.CFrame:PointToObjectSpace(r.Position)
		local half = lid.body.Size / 2
		local at = lid.body.CFrame:PointToWorldSpace(Vector3.new(math.clamp(rel.X, -half.X, half.X), math.clamp(rel.Y, -half.Y, half.Y), math.clamp(rel.Z, -half.Z, half.Z)))
		for _, p in fighters(lid) do
			remote:FireClient(p, "Bonk", at)
		end
		remote:FireClient(player, "Hit", false, if open then "too far" else "closed")
	end
end

function BigLidService.Init()
	if not C.Enabled then
		return
	end
	root = Instance.new("Folder")
	root.Name = "BigLids"
	root.Parent = workspace
	local remotes = ReplicatedStorage:FindFirstChild("Remotes")
	if not remotes then
		local f = Instance.new("Folder")
		f.Name = "Remotes"
		f.Parent = ReplicatedStorage
		remotes = f
	end
	remote = Instance.new("RemoteEvent")
	remote.Name = "BigLid"
	remote.Parent = remotes
	-- Shooters (GunService): a shot on Big Lid's open keyhole lands like a swing (your own raft's lid only).
	ShotNow.Register("BigLid", function(inst: Instance): Instance?
		for _, lid in lids do
			if lid.keyhole == inst then
				return inst
			end
		end
		return nil
	end, function(player: Player, target: Instance, _at: Vector3)
		local raft = RaftService.GetPlayRaft(player)
		local lid = raft and lids[raft]
		if lid and lid.keyhole == target then
			onRequest(player, "Hit")
		end
	end)
end

function BigLidService.Start()
	if not C.Enabled then
		return
	end
	remote.OnServerEvent:Connect(onRequest)
	local rafts = workspace:WaitForChild("Rafts")
	local function watch(raft: Instance)
		if not raft:IsA("Model") then
			return
		end
		task.defer(ensure, raft)
		local flag = C.AfterFlag
		if typeof(flag) == "string" then
			raft:GetAttributeChangedSignal(flag):Connect(function()
				ensure(raft)
			end)
		end
		for _, attr in { "OriginZ", "TownZ" } do
			raft:GetAttributeChangedSignal(attr):Connect(function()
				drop(raft)
				ensure(raft)
			end)
		end
	end
	for _, r in rafts:GetChildren() do
		watch(r)
	end
	rafts.ChildAdded:Connect(watch)
	rafts.ChildRemoved:Connect(function(r)
		if r:IsA("Model") then
			drop(r)
		end
	end)
	-- Coming near the gold (or the chest) wakes it.
	task.spawn(function()
		while true do
			task.wait(0.4)
			for raft, lid in lids do
				if lid.state == "Sleep" and not lid.waking and os.clock() >= lid.retryAt then
					for _, p in Players:GetPlayers() do
						if RaftService.GetPlayRaft(p) == raft then
							local r = aliveRoot(p)
							if r then
								local near = (r.Position - lid.body.Position).Magnitude <= C.WakeRange
								for _, g in lid.gold do
									if near then
										break
									end
									near = (r.Position - g).Magnitude <= C.WakeRange
								end
								if near then
									wake(lid, p)
									break
								end
							end
						end
					end
				end
			end
		end
	end)
	Players.PlayerRemoving:Connect(function(p)
		lastHit[p] = nil
	end)
end

return BigLidService
