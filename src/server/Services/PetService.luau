--!strict
-- Rescued pet (ideas.md #13): a seagull. Server decides everything.
--
-- Rescue: every PET_RESCUE_INTERVAL s, in daytime, each raft where a player has no pet rolls PET_RESCUE_CHANCE to
-- get a stranded gull on a crate (DebrisService debris item "Seagull", Weight 0 so it never appears on its own).
-- Hooking it (F, the normal debris hook) rescues it: DebrisService calls our catch handler instead of the inventory.
-- Pet: a Model "Pet_<UserId>" in workspace.Pets (attributes OwnerId, State = "Perch" | "Out" | "Back", Carrying).
-- It perches PET_PERCH_HEIGHT over the owner's play raft (or over the owner if there is none). Every
-- PET_FETCH_INTERVAL s (not at night unless PET_FETCH_AT_NIGHT) it flies to the nearest free debris within
-- PET_FETCH_RANGE of the perch, takes it (DebrisService.Take) and brings it back: InventoryService.Add to the owner.
-- Player attribute HasPet (boolean). Session only: not saved yet (needs a field in SaveService).
--
-- Remotes.Pet: client FireServer("Send") asks the gull to fetch now (PET_SEND_COOLDOWN). Server replies
--   ("Send", ok, reason) with reason "no pet" | "busy" | "too soon" | "night" | "nothing near"; anything else is ignored.
-- Server -> client: ("Rescued"), ("Fetched", item, amount), ("Flock") when someone who has a gull hooks another one.
--
-- Hats and tricks (Config.PET_HAT): GiveHat(player) puts a found hat on the gull (model attribute Hat, player
-- attribute PetHat); a "Send" with nothing to fetch does a backflip (model attribute TrickAt = server time) and replies
-- ("Send", true, "trick"). Server -> client ("Hat", hatName) for the toast.
-- Server API: PetService.HasPet(player), GivePet(player) -> boolean, GiveHat(player) -> boolean, SpawnStranded(raft) -> BasePart?,
--   PetRescued signal (player).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local CanAct = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("CanAct"))
local DebrisService = require(script.Parent:WaitForChild("DebrisService"))
local SolidService = require(script.Parent:WaitForChild("SolidService"))
local InventoryService = require(script.Parent:WaitForChild("InventoryService"))
local RaftService = require(script.Parent:WaitForChild("RaftService"))
local ShipsLogService = require(script.Parent:WaitForChild("ShipsLogService"))

type PetState = {
	model: Model,
	root: BasePart,
	state: string, -- "Perch" | "Out" | "Back"
	target: BasePart?,
	fishSpot: Vector3?, -- diving for a fish here (PET_FISH)
	carrying: { item: string, amount: number }?,
	outStart: number,
	backStart: number, -- when it turned for home (PET_GIFT.BackSeconds)
	nextFetch: number,
	lastSend: number,
	idleKind: string, -- while perched (brother A 2026-12-09 "bird isn't stationary"): "Hop" | "Circle" | "Shoulder" | "Hover"
	idleUntil: number,
	idleSpot: Vector3?,
	nextHop: number,
	nextTalk: number,
}

local PetService = {}

local rescuedEvent = Instance.new("BindableEvent")
PetService.PetRescued = rescuedEvent.Event

local folder: Folder
local petEvent: RemoteEvent
local pets: { [Player]: PetState } = {}
local stranded: { [Model]: BasePart } = {} -- raft -> its stranded-gull crate
local lastRequest: { [Player]: number } = {}
local rng = Random.new()

local function isNight(): boolean
	return workspace:GetAttribute("IsNight") == true
end

local function rootOf(player: Player): BasePart?
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if humanoid and humanoid.Health > 0 and root and root:IsA("BasePart") then
		return root
	end
	return nil
end

-- A simple block gull. TODO(brother): real seagull model + flap animation + cry sound (docs/art-needed.md).
local function makePart(name: string, size: Vector3, color: Color3, shape: Enum.PartType?): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.Color = color
	p.Shape = shape or Enum.PartType.Block
	p.Material = Enum.Material.SmoothPlastic
	p.CanCollide = false
	p.CanTouch = false
	p.CanQuery = false -- never blocks the hook / build aim
	p.CastShadow = false
	p.Massless = true
	return p
end

local function buildGull(): (Model, BasePart)
	local model = Instance.new("Model")
	model.Name = "Gull"
	local body = makePart("Body", Vector3.new(1.1, 0.9, 1.8), Color3.fromRGB(245, 245, 240))
	body.Anchored = true
	body.Parent = model
	local function add(name: string, size: Vector3, color: Color3, offset: CFrame, shape: Enum.PartType?)
		local p = makePart(name, size, color, shape)
		p.CFrame = body.CFrame * offset
		p.Anchored = false
		local weld = Instance.new("WeldConstraint")
		weld.Part0 = body
		weld.Part1 = p
		weld.Parent = p
		p.Parent = model
	end
	-- Facing -Z (LookVector) like a CFrame.lookAt.
	add("Head", Vector3.new(0.8, 0.8, 0.8), Color3.fromRGB(250, 250, 250), CFrame.new(0, 0.45, -1), Enum.PartType.Ball)
	add("Beak", Vector3.new(0.2, 0.2, 0.6), Color3.fromRGB(240, 170, 40), CFrame.new(0, 0.4, -1.55))
	add("EyeL", Vector3.new(0.12, 0.12, 0.12), Color3.fromRGB(20, 20, 20), CFrame.new(-0.33, 0.55, -1.2), Enum.PartType.Ball)
	add("EyeR", Vector3.new(0.12, 0.12, 0.12), Color3.fromRGB(20, 20, 20), CFrame.new(0.33, 0.55, -1.2), Enum.PartType.Ball)
	add("WingL", Vector3.new(1.6, 0.12, 0.9), Color3.fromRGB(150, 155, 165), CFrame.new(-1.2, 0.25, 0.05))
	add("WingR", Vector3.new(1.6, 0.12, 0.9), Color3.fromRGB(150, 155, 165), CFrame.new(1.2, 0.25, 0.05))
	add("Tail", Vector3.new(0.7, 0.12, 0.6), Color3.fromRGB(60, 60, 65), CFrame.new(0, 0.1, 1.15))
	model.PrimaryPart = body
	return model, body
end

-- A found hat for the player's gull (Config.PET_HAT; ChestService calls it). A different hat from the one it wears.
-- Player attribute PetHat (session) and pet model attribute Hat = index into Config.PET_HAT.Hats. true if given.
function PetService.GiveHat(player: Player): boolean
	local pet = pets[player]
	if not pet then
		return false
	end
	local hats = Config.PET_HAT.Hats
	local now = player:GetAttribute("PetHat")
	local pick = rng:NextInteger(1, #hats)
	if pick == now then
		pick = pick % #hats + 1
	end
	player:SetAttribute("PetHat", pick)
	pet.model:SetAttribute("Hat", pick)
	petEvent:FireClient(player, "Hat", hats[pick])
	return true
end

function PetService.HasPet(player: Player): boolean
	return pets[player] ~= nil
end

local function perchPosition(player: Player): Vector3?
	local raft = RaftService.GetPlayRaft(player)
	local root = rootOf(player)
	-- Away from the raft (swimming, at a place)? The gull comes along and works there (brother A 2026-12-09: "can't
	-- tell gull to work without being close to raft"): it hovers over its owner and fetches junk near them.
	if root and raft and raft:GetAttribute("OriginX") ~= nil then
		local core = Vector3.new(raft:GetAttribute("OriginX") :: number, root.Position.Y, raft:GetAttribute("OriginZ") :: number)
		if (root.Position - core).Magnitude > Config.PET_FOLLOW_DISTANCE then
			return root.Position + Vector3.new(0, Config.PET_FOLLOW_HEIGHT, 0)
		end
	end
	if raft and raft.Parent and raft:GetAttribute("OriginX") ~= nil then
		return Vector3.new(
			raft:GetAttribute("OriginX") :: number,
			(raft:GetAttribute("OriginY") :: number) + Config.PET_PERCH_HEIGHT,
			raft:GetAttribute("OriginZ") :: number
		)
	end
	return if root then root.Position + Vector3.new(2, 4, 0) else nil
end

-- Standing in a Play dome on the Dock (brother A 2026-12-12: "if you're in [a dome] your bird sits on shoulder").
local function inDome(player: Player): boolean
	return player:GetAttribute("InLobby") == true and player:GetAttribute("LobbyBoat") ~= nil
end

local function awayFromRaft(player: Player): boolean
	local raft = RaftService.GetPlayRaft(player)
	local root = rootOf(player)
	if not raft or not root or raft:GetAttribute("OriginX") == nil then
		return root ~= nil
	end
	local core = Vector3.new(raft:GetAttribute("OriginX") :: number, root.Position.Y, raft:GetAttribute("OriginZ") :: number)
	return (root.Position - core).Magnitude > Config.PET_FOLLOW_DISTANCE
end

function PetService.GivePet(player: Player): boolean
	if pets[player] or not player.Parent then
		return false
	end
	local model, body = buildGull()
	model.Name = `Pet_{player.UserId}`
	model:SetAttribute("OwnerId", player.UserId)
	model:SetAttribute("State", "Perch")
	model:SetAttribute("Hat", player:GetAttribute("PetHat")) -- the hat it found before (Config.PET_HAT)
	local start = perchPosition(player) or Vector3.new(0, 10, 0)
	model:PivotTo(CFrame.new(start))
	model.Parent = folder
	pets[player] = {
		model = model,
		root = body,
		state = "Perch",
		target = nil,
		carrying = nil,
		outStart = 0,
		backStart = 0,
		nextFetch = os.clock() + Config.PET_FETCH_INTERVAL,
		lastSend = -math.huge,
		idleKind = "Hover",
		idleUntil = 0,
		idleSpot = nil,
		nextHop = 0,
		nextTalk = os.clock() + rng:NextNumber(Config.PET_TALK_MIN, Config.PET_TALK_MAX),
	}
	player:SetAttribute("HasPet", true)
	return true
end

local function removePet(player: Player)
	local pet = pets[player]
	if pet then
		pet.model:Destroy()
		pets[player] = nil
	end
	if player.Parent then
		player:SetAttribute("HasPet", nil)
	end
end

-- The debris hook pulled in a stranded gull.
local function onGullCaught(player: Player, _amount: number): number
	if PetService.GivePet(player) then
		petEvent:FireClient(player, "Rescued")
		ShipsLogService.AddEntry(player, "Rescued a seagull stranded on a crate. It stayed with the raft.")
		rescuedEvent:Fire(player)
		return 1
	end
	petEvent:FireClient(player, "Flock") -- already has one: this gull flies off
	return 0
end

function PetService.SpawnStranded(raft: Model): BasePart?
	if not raft.Parent or raft:GetAttribute("OriginX") == nil then
		return nil
	end
	local old = stranded[raft]
	if old and old.Parent then
		return nil -- one at a time per raft
	end
	local crate = DebrisService.Spawn(raft, "Seagull")
	local gull, body = buildGull()
	gull:PivotTo(crate.CFrame * CFrame.new(0, crate.Size.Y / 2 + 0.6, 0))
	body.Anchored = false -- welded to the drifting crate instead
	local weld = Instance.new("WeldConstraint")
	weld.Part0 = crate
	weld.Part1 = body
	weld.Parent = body
	gull.Parent = crate
	game:GetService("CollectionService"):AddTag(gull, "StrandedGull") -- PetLook.client draws it as the white sky gull
	local tag = Instance.new("BillboardGui")
	tag.Name = "HelpTag"
	tag.Size = UDim2.fromOffset(110, 26)
	tag.StudsOffset = Vector3.new(0, 3.2, 0)
	tag.MaxDistance = 120
	tag.AlwaysOnTop = true
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 0.35
	label.BackgroundColor3 = Color3.fromRGB(20, 40, 60)
	label.TextColor3 = Color3.fromRGB(255, 255, 255)
	label.Font = Enum.Font.GothamBold
	label.TextScaled = true
	label.Text = "Stranded gull!"
	label.Parent = tag
	tag.Parent = crate
	stranded[raft] = crate
	return crate
end

local function needsPet(raft: Model): boolean
	for _, player in Players:GetPlayers() do
		if not pets[player] and RaftService.GetPlayRaft(player) == raft then
			return true
		end
	end
	return false
end

local function rescueTick()
	if isNight() then
		return
	end
	local rafts = workspace:FindFirstChild("Rafts")
	if not rafts then
		return
	end
	for _, raft in rafts:GetChildren() do
		if raft:IsA("Model") and needsPet(raft) and rng:NextNumber() < Config.PET_RESCUE_CHANCE then
			PetService.SpawnStranded(raft)
		end
	end
end

local function flyToward(pet: PetState, goal: Vector3, dt: number): boolean
	local pos = pet.root.Position
	local delta = goal - pos
	local dist = delta.Magnitude
	if dist > 250 then
		pet.model:PivotTo(CFrame.new(goal)) -- owner respawned far away: just appear
		return true
	end
	if dist < 0.6 then
		return true
	end
	local move = math.min(Config.PET_FLY_SPEED * dt, dist)
	-- a gull flies over a roof or wall, never through it (boss 2026-12-13, SolidService)
	local newPos = SolidService.Fly(pos, pos + delta.Unit * move, { ignore = { pet.model } })
	if (newPos - (pos + delta.Unit * move)).Magnitude > 0.05 then
		local since = (pet :: any).blockedSince or os.clock()
		;(pet :: any).blockedSince = since
		if os.clock() - since > 2.5 then -- boxed out (owner in a closed room): it comes round the back, out of sight
			(pet :: any).blockedSince = nil
			pet.model:PivotTo(CFrame.new(goal))
			return true
		end
	else
		(pet :: any).blockedSince = nil
	end
	local flat = Vector3.new(delta.X, 0, delta.Z)
	local look = if flat.Magnitude > 0.05 then CFrame.lookAt(newPos, newPos + flat) else CFrame.new(newPos) * pet.root.CFrame.Rotation
	pet.model:PivotTo(look)
	return dist - move < 0.6
end

-- The gull says a short line (a bubble over it, Pet.client). Attribute "Say" = "<text>|<counter>" so repeats show.
local sayCount = 0
local function say(pet: PetState, kind: string)
	local lines = (Config.PET_LINES :: any)[kind]
	if not lines or #lines == 0 then
		return
	end
	sayCount += 1
	pet.model:SetAttribute("Say", `{lines[rng:NextInteger(1, #lines)]}|{sayCount}`)
	pet.nextTalk = os.clock() + rng:NextNumber(Config.PET_TALK_MIN, Config.PET_TALK_MAX)
end

-- What the gull talks about right now (night, owner hungry or thirsty, owner swimming, else idle chatter).
local function talkKind(player: Player): string
	if isNight() then
		return "Night"
	end
	local hunger, thirst = player:GetAttribute("Hunger"), player:GetAttribute("Thirst")
	if (typeof(hunger) == "number" and hunger < 30) or (typeof(thirst) == "number" and thirst < 30) then
		return "Hungry"
	end
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if humanoid and humanoid:GetState() == Enum.HumanoidStateType.Swimming then
		return "Water"
	end
	return "Idle"
end

-- Where the perched gull wants to be this frame: it hops around the deck, circles the raft, rides on its owner's
-- shoulder or hovers over the core, changing every few seconds (Config.PET_IDLE_*).
local function idleGoal(player: Player, pet: PetState, perch: Vector3, now: number): Vector3
	local raft = RaftService.GetPlayRaft(player)
	local root = rootOf(player)
	if root and inDome(player) then
		if pet.idleKind ~= "Shoulder" then
			pet.idleKind = "Shoulder"
			pet.idleUntil = now + 1
			pet.model:SetAttribute("Idle", "Shoulder")
		end
		pet.idleUntil = math.max(pet.idleUntil, now + 1) -- stays put while you're in the dome
		return (root.CFrame * CFrame.new(Config.PET_SHOULDER_OFFSET)).Position
	end
	if now >= pet.idleUntil then
		local roll = rng:NextNumber()
		local w = Config.PET_IDLE_WEIGHTS
		if roll < w.Hop then
			pet.idleKind = "Hop"
		elseif roll < w.Hop + w.Circle then
			pet.idleKind = "Circle"
		elseif roll < w.Hop + w.Circle + w.Shoulder then
			pet.idleKind = "Shoulder"
		else
			pet.idleKind = "Hover"
		end
		if isNight() and pet.idleKind == "Circle" then
			pet.idleKind = "Shoulder" -- scared at night: stays close
		end
		pet.idleUntil = now + rng:NextNumber(Config.PET_IDLE_MIN, Config.PET_IDLE_MAX)
			* (if pet.idleKind == "Shoulder" then Config.PET_SHOULDER_STAY else 1)
		pet.idleSpot = nil
		pet.model:SetAttribute("Seated", nil)
		pet.nextHop = 0
		pet.model:SetAttribute("Idle", pet.idleKind)
	end
	local kind = pet.idleKind
	if awayFromRaft(player) then
		-- With its owner out in the water: circle low over them.
		local a = now * 0.9
		return perch + Vector3.new(math.cos(a) * 5, math.sin(now * 1.7) * 0.6, math.sin(a) * 5)
	end
	if kind == "Hop" and raft then
		if not pet.idleSpot or now >= pet.nextHop then
			local pieces = {}
			for _, piece in raft:GetChildren() do
				if piece:IsA("BasePart") and piece:GetAttribute("GridX") ~= nil then
					table.insert(pieces, piece)
				end
			end
			if #pieces > 0 then
				local piece = pieces[rng:NextInteger(1, #pieces)]
				local half = Config.RAFT_CELL_SIZE * 0.35
				pet.idleSpot = piece.Position + Vector3.new(rng:NextNumber(-half, half), piece.Size.Y / 2 + 0.5, rng:NextNumber(-half, half))
			end
			pet.nextHop = now + rng:NextNumber(1.2, 2.6)
		end
		local spot = pet.idleSpot or perch
		local hop = math.max(0, math.sin(now * 7)) * 0.5 -- little hops while it walks about
		return spot + Vector3.new(0, hop, 0)
	elseif kind == "Circle" then
		local r = Config.PET_CIRCLE_RADIUS
		local a = now * 0.55
		return perch + Vector3.new(math.cos(a) * r, 3 + math.sin(now * 1.3), math.sin(a) * r)
	elseif kind == "Shoulder" and root then
		return (root.CFrame * CFrame.new(Config.PET_SHOULDER_OFFSET)).Position
	end
	return perch + Vector3.new(0, math.sin(now * 2) * 0.15, 0)
end

local function setState(pet: PetState, state: string)
	pet.state = state
	if state == "Back" then
		pet.backStart = os.clock()
	end
	pet.model:SetAttribute("State", state)
	pet.model:SetAttribute("Seated", nil) -- flies back to the shoulder after a trip, never pops there
end

-- A fish for the gull (PET_FISH): like the rod's pick (time of day), with rare fish likelier per Gull Training level.
local function gullFish(player: Player): string?
	local F = Config.PET_FISH
	local level = math.clamp(InventoryService.Get(player, "GullTraining"), 0, F.MaxLevel)
	local RareFindService = require(script.Parent:WaitForChild("RareFindService")) :: any
	local isNight = workspace:GetAttribute("IsNight") == true
	local pool, total = {}, 0
	for name, fish in Config.FISH_TYPES :: { [string]: any } do
		if fish.Time == "Any" or (fish.Time == "Night") == isNight then
			local _, rank = RareFindService.GetRarity(name)
			local w = fish.Weight * (1 + F.RarityBoost * level) ^ (rank or 0)
			table.insert(pool, { name = name, w = w })
			total += w
		end
	end
	table.sort(pool, function(a, b)
		return a.name < b.name
	end)
	local roll = rng:NextNumber() * total
	for _, e in pool do
		roll -= e.w
		if roll <= 0 then
			return e.name
		end
	end
	return if #pool > 0 then pool[#pool].name else nil
end

-- Boss 2026-12-14: "it give us like so many ... it needs to just give us fish". At most PET_FISH.Max fish per
-- PET_FISH.Window seconds, and PET_FISH.Every seconds apart. Times of the fish each player got (weak: leavers go).
local fishLog: { [Player]: { number } } = setmetatable({}, { __mode = "k" }) :: any
local function fishReady(player: Player): boolean
	local F = Config.PET_FISH
	local now = os.clock()
	local log = fishLog[player] or {}
	for i = #log, 1, -1 do
		if now - log[i] > F.Window then
			table.remove(log, i)
		end
	end
	fishLog[player] = log
	if #log >= F.Max then
		return false
	end
	return #log == 0 or now - log[#log] >= F.Every
end

-- A real gull sound from the bird (Pet.client plays it 3D from the gull). Attribute "Call" = "<kind>|<counter>".
local callCount = 0
local function call(pet: PetState, kind: string)
	callCount += 1
	pet.model:SetAttribute("Call", `{kind}|{callCount}`)
end

local function sendOut(pet: PetState, perch: Vector3, player: Player): boolean
	if Config.PET_FISH.OnlyFish then
		-- fish only: no junk trips, and no trip at all until a fish is allowed again
		if not fishReady(player) then
			return false
		end
		local a = rng:NextNumber(0, math.pi * 2)
		local r = rng:NextNumber(12, Config.PET_FISH.Range)
		pet.fishSpot = Vector3.new(perch.X + math.cos(a) * r, Config.RAFT_DECK_Y + Config.WATER_SURFACE_OFFSET + 0.5, perch.Z + math.sin(a) * r)
		pet.target = nil
		pet.outStart = os.clock()
		setState(pet, "Out")
		return true
	end
	local target = DebrisService.FindNearest(perch, Config.PET_FETCH_RANGE)
	if not target or rng:NextNumber() < Config.PET_FISH.Chance then
		-- dive for a fish: a spot on the water a little way out
		local a = rng:NextNumber(0, math.pi * 2)
		local r = rng:NextNumber(12, Config.PET_FISH.Range)
		pet.fishSpot = Vector3.new(perch.X + math.cos(a) * r, Config.RAFT_DECK_Y + Config.WATER_SURFACE_OFFSET + 0.5, perch.Z + math.sin(a) * r)
		pet.target = nil
		pet.outStart = os.clock()
		setState(pet, "Out")
		return true
	end
	pet.fishSpot = nil
	pet.target = target
	pet.outStart = os.clock()
	setState(pet, "Out")
	return true
end

local function step(dt: number)
	local now = os.clock()
	for player, pet in pets do
		if not pet.model.Parent then
			pets[player] = nil
			continue
		end
		local perch = perchPosition(player)
		if not perch then
			continue -- owner dead and no raft: hover where it is
		end
		if pet.state == "Perch" then
			local goal = idleGoal(player, pet, perch, now)
			local root = rootOf(player)
			if pet.idleKind == "Shoulder" and root and (inDome(player) or not awayFromRaft(player))
				and (pet.model:GetAttribute("Seated") or (goal - pet.root.Position).Magnitude < 0.8) then
				-- seated: ride along exactly (no trailing behind a walking owner); PetLook.client draws it glued locally
				pet.model:PivotTo(CFrame.new(goal) * root.CFrame.Rotation)
				pet.model:SetAttribute("Seated", true)
			else
				pet.model:SetAttribute("Seated", nil)
				flyToward(pet, goal, dt)
			end
			if now >= pet.nextTalk then
				-- mostly a real gull call from the bird; only now and then a tiny bubble (boss 2026-12-14: "shouldn't
				-- have that much text ... it should speak")
				if rng:NextNumber() < Config.PET_TALK_TEXT then
					say(pet, talkKind(player))
				else
					call(pet, "Call")
					pet.nextTalk = now + rng:NextNumber(Config.PET_TALK_MIN, Config.PET_TALK_MAX)
				end
			end
			if inDome(player) then
				pet.nextFetch = math.max(pet.nextFetch, now + 3) -- no fetching from the shoulder in a dome
			end
			if now >= pet.nextFetch then
				if (Config.PET_FETCH_AT_NIGHT or not isNight()) and sendOut(pet, perch, player) then
					continue
				end
				pet.nextFetch = now + 5 -- nothing near (or night): look again soon
			end
		elseif pet.state == "Out" and pet.fishSpot then
			local spot = pet.fishSpot :: Vector3
			if now - pet.outStart > Config.PET_FETCH_MAX_SECONDS then
				pet.fishSpot = nil
				setState(pet, "Back")
			elseif flyToward(pet, spot, dt) then
				pet.fishSpot = nil
				local fish = if rng:NextNumber() < Config.PET_FISH.Catch and fishReady(player) then gullFish(player) else nil -- some dives miss
				if fish then
					table.insert(fishLog[player], os.clock())
					pet.carrying = { item = fish, amount = 1 }
					pet.model:SetAttribute("Carrying", fish)
				end
				setState(pet, "Back")
			end
		elseif pet.state == "Out" then
			local target = pet.target
			if not target or not target.Parent or target:GetAttribute("HookedBy") ~= nil
				or now - pet.outStart > Config.PET_FETCH_MAX_SECONDS then
				pet.target = nil
				setState(pet, "Back") -- someone hooked it first, it drifted off, or too far
				continue
			end
			if flyToward(pet, target.Position + Vector3.new(0, 1.5, 0), dt) then
				local item, amount = DebrisService.Take(target)
				pet.target = nil
				if item and amount > 0 then
					pet.carrying = { item = item, amount = amount }
					pet.model:SetAttribute("Carrying", item)
				end
				setState(pet, "Back")
			end
		else -- "Back"
			-- Carrying something: it brings it to its owner (PET_GIFT), not just back to the perch.
			local G = Config.PET_GIFT
			local ownerRoot = rootOf(player)
			-- (never under the sea: an owner diving gets it at the surface above them)
			local goal = if pet.carrying and ownerRoot
				then Vector3.new(ownerRoot.Position.X, math.max(ownerRoot.Position.Y + G.Above, Config.RAFT_DECK_Y + Config.WATER_SURFACE_OFFSET + G.Above), ownerRoot.Position.Z)
				else perch
			local arrived = flyToward(pet, goal, dt)
			if pet.carrying and not arrived
				and ((goal - pet.root.Position).Magnitude <= G.Near or now - pet.backStart > G.BackSeconds) then
				arrived = true -- close enough over a walking owner, or it gave up chasing: drop it here
			end
			if arrived then
				local carrying = pet.carrying
				if carrying then
					local added = 0
					local playRaft = RaftService.GetPlayRaft(player)
					local giftAt = if ownerRoot then ownerRoot.Position + Vector3.new(0, 1.5, 0) else pet.root.Position
					if (Config.FISH_TYPES :: any)[carrying.item] and Config.PET_FISH.DropNear and playRaft then
						-- A fish is dropped next to its owner, not put in the bag (boss 2026-12-11: "shouldnt auto go
						-- in bag they drop it near you"). It lies loose like any carried thing: pick it up to keep it.
						local CarryService = require(script.Parent:WaitForChild("CarryService")) :: any
						local base = if ownerRoot then ownerRoot.Position else perch
						local a = rng:NextNumber(0, math.pi * 2)
						local r = Config.PET_FISH.DropNear
						local thing = CarryService.Spawn(playRaft, carrying.item, carrying.amount, base + Vector3.new(math.cos(a) * r, 0, math.sin(a) * r))
						giftAt = thing.Position
						added = carrying.amount
					else
						added = InventoryService.Add(player, carrying.item, carrying.amount)
					end
					if added > 0 then
						-- the item pops with a sparkle where it landed and the gull does a happy flap (PetLook.client)
						sayCount += 1
						pet.model:SetAttribute("Gift", `{carrying.item}|{math.floor(giftAt.X * 10) / 10},{math.floor(giftAt.Y * 10) / 10},{math.floor(giftAt.Z * 10) / 10}|{added}|{sayCount}`)
					end
					petEvent:FireClient(player, "Fetched", carrying.item, added)
					if added > 0 and (Config.FISH_TYPES :: any)[carrying.item] then
						local RareFindService = require(script.Parent:WaitForChild("RareFindService")) :: any
						RareFindService.Announce(player, carrying.item) -- a rare fish from your gull gets the big call-out
					end
					call(pet, "Drop") -- a happy squawk as it drops it, no words
				end
				pet.carrying = nil
				pet.model:SetAttribute("Carrying", nil)
				pet.nextFetch = now + Config.PET_FETCH_INTERVAL
				setState(pet, "Perch")
			end
		end
	end
end

local function onRequest(player: Player, action: any)
	if not CanAct.Check(player) then
		return -- down or dead: hands off (CanAct)
	end
	if action ~= "Send" then
		return -- not a real action: ignore without a reply
	end
	local now = os.clock()
	if now - (lastRequest[player] or -math.huge) < Config.PET_REQUEST_COOLDOWN then
		return -- spam: ignore
	end
	lastRequest[player] = now
	local function reply(ok: boolean, reason: string?)
		petEvent:FireClient(player, "Send", ok, reason)
	end
	local pet = pets[player]
	if not pet then
		reply(false, "no pet")
		return
	end
	if pet.state ~= "Perch" then
		reply(false, "busy")
		return
	end
	local function trick(): boolean -- nothing to fetch now: a trick instead (Config.PET_HAT)
		local at = pet.model:GetAttribute("TrickAt")
		local serverNow = workspace:GetServerTimeNow()
		if typeof(at) ~= "number" or serverNow - at >= Config.PET_HAT.TrickCooldown then
			pet.model:SetAttribute("TrickAt", serverNow)
			reply(true, "trick")
			return true
		end
		return false
	end
	if now - pet.lastSend < Config.PET_SEND_COOLDOWN then
		if not trick() then
			reply(false, "too soon")
		end
		return
	end
	if isNight() and not Config.PET_FETCH_AT_NIGHT then
		if not trick() then
			reply(false, "night")
		end
		return
	end
	local perch = perchPosition(player)
	if not perch or not sendOut(pet, perch, player) then
		if not trick() then -- nothing to fetch: a backflip instead (PetLook.client draws it from TrickAt)
			reply(false, if Config.PET_FISH.OnlyFish then "too soon" else "nothing near")
		end
		return
	end
	pet.lastSend = now
	reply(true)
end

function PetService.Init()
	folder = Instance.new("Folder")
	folder.Name = "Pets"
	folder.Parent = workspace

	local remotes = ReplicatedStorage:FindFirstChild("Remotes")
	if not remotes then
		remotes = Instance.new("Folder")
		remotes.Name = "Remotes"
		remotes.Parent = ReplicatedStorage
	end
	petEvent = Instance.new("RemoteEvent")
	petEvent.Name = "Pet"
	petEvent.Parent = remotes

	DebrisService.SetCatchHandler("Seagull", onGullCaught)
end

-- Studio-only test hook: ServerStorage.PetServiceDebug:Invoke("Give", player) / ("Strand", player) /
-- ("State", player) / ("FetchNow", player) / ("Remove", player). Not made in live servers.
local function makeStudioDebugHook()
	local hook = Instance.new("BindableFunction")
	hook.Name = "PetServiceDebug"
	hook.OnInvoke = function(action: string, player: any): any
		if typeof(player) ~= "Instance" or not player:IsA("Player") then
			return nil
		end
		if action == "Give" then
			return PetService.GivePet(player)
		elseif action == "Hat" then
			return PetService.GiveHat(player)
		elseif action == "Strand" then
			local raft = RaftService.GetPlayRaft(player)
			return raft and PetService.SpawnStranded(raft)
		elseif action == "State" then
			local pet = pets[player]
			return pet and pet.state
		elseif action == "FetchNow" then
			local pet = pets[player]
			if pet then
				pet.nextFetch = 0
			end
			return pet ~= nil
		elseif action == "Remove" then
			removePet(player)
			return true
		end
		return nil
	end
	hook.Parent = game:GetService("ServerStorage")
end

function PetService.Start()
	petEvent.OnServerEvent:Connect(onRequest)
	RunService.Heartbeat:Connect(step)
	Players.PlayerRemoving:Connect(function(player)
		removePet(player)
		lastRequest[player] = nil
	end)
	if RunService:IsStudio() then
		makeStudioDebugHook()
	end
	while true do
		task.wait(Config.PET_RESCUE_INTERVAL)
		for raft, crate in stranded do
			if not crate.Parent or not raft.Parent then
				stranded[raft] = nil
			end
		end
		rescueTick()
	end
end

return PetService
