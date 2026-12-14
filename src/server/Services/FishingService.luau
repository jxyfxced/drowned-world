--!strict
-- Cast, reel minigame, fish logbook. The server decides everything: where the bobber lands, when
-- a fish bites, which fish it is, and whether the reel is won.
--
-- Client requests: ReplicatedStorage.Remotes.FishingRequest:FireServer(action, ...)
--   "Cast", aimPoint: Vector3   -- throw the bobber toward this point
--   "Hook"                      -- strike when the bobber dips (must be inside FISH_BITE_WINDOW)
--   "Zone", centre: number      -- during the reel: where the client's catch zone is (0..1)
--   "Cancel"                    -- reel the line in
--   "Eat", fishName: string     -- eat one raw fish from the inventory
-- Server replies: FireClient(player, ...)
--   "Cast", ok, reason? | "Hook", ok, reason? | "Eat", ok, reasonOrFish, food?
--   "Bite"                      -- a fish is on: hook it now
--   "Reel", info                -- reel started: { pattern, zone, gain, loss, start, maxSeconds }
--   "Progress", progress, tension, pulling -- server's reel progress + line tension (0..1), a few times a second
--   "Caught", fishName, firstTime
--   "Ended", reason             -- "got away", "too slow", "line snapped", "cancelled", "died"
--
-- The reel: the fish moves on a bar by FishMotion (same maths on client and server). The client
-- moves the catch zone and reports where it is; the server limits how fast the zone may move and
-- adds/removes progress itself.
--
-- Caught fish go to InventoryService as items ("Item_<Fish>"). The logbook is Player attributes
-- "Fish_<Fish>" = times caught.
--
-- Server API:
--   FishingService.IsFishing(player): boolean
--   FishingService.GetLogbook(player): { [string]: number }   -- for SaveService
--   FishingService.SetLogbook(player, book)                   -- for SaveService (load)
-- Casting needs a "FishingRod" item when Config.FISH_NEEDS_ROD (crafted by hand, CraftingService); it is not used up.
-- Decided (docs/decisions.md): one rod for now; rod tiers come with bench tier 3 (Stage 2).

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local CanAct = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("CanAct"))
local FishMotion = require(Shared:WaitForChild("FishMotion"))
local InventoryService = require(script.Parent:WaitForChild("InventoryService"))
local SurvivalService = require(script.Parent:WaitForChild("SurvivalService"))
local RareFindService = require(script.Parent:WaitForChild("RareFindService"))
local GearService = require(script.Parent:WaitForChild("GearService"))
local RaftService = require(script.Parent:WaitForChild("RaftService"))
local ToolLookService = require(script.Parent:WaitForChild("ToolLookService"))

local LOG_PREFIX = "Fish_"
local PROGRESS_SEND_INTERVAL = 0.2

type FishType = { Weight: number, Speed: number, Zone: number, Loss: number, Food: number, Time: string }

type Session = {
	state: string, -- "Waiting" | "Bite" | "Reeling"
	bobber: Part,
	handAttachment: Attachment,
	biteAt: number,
	biteEnds: number,
	fish: string?,
	pattern: FishMotion.Pattern?,
	zone: number,
	zoneTime: number,
	progress: number,
	easy: boolean?, -- one of the player's first FISH_EASY.FirstCatches catches: auto-hook, no loss, no yank
	big: number?, -- cast inside an NPC base's FishingSpot: bigger fish weight (pickFish)
	zoneSize: number?, -- catch zone height for this reel (fish.Zone x FISH_EASY.ZoneMult)
	tension: number?, -- B-AI fishing fight: line tension 0..1 (Config.FISH_FIGHT); 1 = the line snaps
	bobberHome: CFrame?, -- where the bobber floats when the fish isn't pulling
	reelStart: number,
	lastProgressSent: number,
}

local FishingService = {}

local requestEvent: RemoteEvent
local bobberFolder: Folder
local sessions: { [Player]: Session } = {}
local lastRequest: { [Player]: number } = {}
local lastEat: { [Player]: number } = {}
local rng = Random.new()

local fishTypes = Config.FISH_TYPES :: { [string]: FishType }

local function getRoot(player: Player): BasePart?
	local character = player.Character
	if not character then
		return nil
	end
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if not humanoid or humanoid.Health <= 0 then
		return nil
	end
	return character:FindFirstChild("HumanoidRootPart") :: BasePart?
end

local function isFinite(n: number): boolean
	return n == n and n ~= math.huge and n ~= -math.huge
end

-- An NPC base's FishingSpot (NpcBaseService, Config.NPC_BASES Area.FishingSpot) round where the bobber lands, or nil.
local function spotAt(at: Vector3): BasePart?
	for _, p in CollectionService:GetTagged("FishingSpot") do
		if p:IsA("BasePart") and p:IsDescendantOf(workspace) then
			local r = p:GetAttribute("Radius")
			if typeof(r) == "number" and (Vector3.new(at.X - p.Position.X, 0, at.Z - p.Position.Z)).Magnitude <= r then
				return p
			end
		end
	end
	return nil
end

-- big > 0 (at a fishers' base): bigger fish come more often (weight x (1 + big x Food / 40)).
local function pickFish(big: number?): string?
	local isNight = workspace:GetAttribute("IsNight") == true
	local total = 0
	local pool = {}
	local function weight(fish: FishType): number
		return fish.Weight * (1 + (big or 0) * fish.Food / 40)
	end
	for name, fish in fishTypes do
		if fish.Time == "Any" or (fish.Time == "Night") == isNight then
			total += weight(fish)
			table.insert(pool, name)
		end
	end
	if #pool == 0 then
		return nil
	end
	table.sort(pool) -- same order every time
	local roll = rng:NextNumber() * total
	for _, name in pool do
		roll -= weight(fishTypes[name])
		if roll <= 0 then
			return name
		end
	end
	return pool[#pool]
end

local function endSession(player: Player, reason: string?)
	local s = sessions[player]
	if not s then
		return
	end
	sessions[player] = nil
	s.bobber:Destroy()
	s.handAttachment:Destroy()
	if reason then
		requestEvent:FireClient(player, "Ended", reason)
	end
end

local function makeBobber(player: Player, root: BasePart, position: Vector3): (Part, Attachment)
	local bobber = Instance.new("Part")
	bobber.Name = "Bobber_" .. player.UserId
	bobber.Shape = Enum.PartType.Ball
	bobber.Size = Vector3.new(0.8, 0.8, 0.8)
	bobber.Color = Color3.fromRGB(220, 60, 50)
	bobber.Material = Enum.Material.SmoothPlastic
	bobber.Anchored = true
	bobber.CanCollide = false
	bobber.CanQuery = false
	bobber.CanTouch = false
	bobber.CFrame = CFrame.new(position)
	bobber:SetAttribute("OwnerUserId", player.UserId)
	bobber:SetAttribute("Bite", false)

	local tip = Instance.new("Attachment")
	tip.Parent = bobber

	local character = root.Parent :: Model
	local hand = character:FindFirstChild("RightHand") or character:FindFirstChild("Right Arm") or root
	local handAttachment = Instance.new("Attachment")
	handAttachment.Name = "FishingLine"
	handAttachment.Parent = hand

	local beam = Instance.new("Beam")
	beam.Attachment0 = handAttachment
	beam.Attachment1 = tip
	beam.Width0 = 0.06
	beam.Width1 = 0.06
	beam.Color = ColorSequence.new(Color3.fromRGB(235, 235, 225))
	beam.FaceCamera = true
	beam.Parent = bobber

	-- B-AI fishing fight: white splash while the fish pulls (fight() below).
	local splash = Instance.new("ParticleEmitter")
	splash.Name = "Splash"
	splash.Enabled = false
	splash.Rate = Config.FISH_FIGHT.SplashRate
	splash.Lifetime = NumberRange.new(0.35, 0.6)
	splash.Speed = NumberRange.new(6, 10)
	splash.SpreadAngle = Vector2.new(35, 35)
	splash.EmissionDirection = Enum.NormalId.Top
	splash.Acceleration = Vector3.new(0, -30, 0)
	splash.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.5), NumberSequenceKeypoint.new(1, 0.1) })
	splash.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.1), NumberSequenceKeypoint.new(1, 1) })
	splash.Color = ColorSequence.new(Color3.fromRGB(235, 248, 255))
	splash.Parent = bobber

	bobber.Parent = bobberFolder
	return bobber, handAttachment
end

local function castLandsOnRaft(position: Vector3): boolean
	local rafts = workspace:FindFirstChild("Rafts")
	if not rafts then
		return false
	end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { rafts }
	local origin = Vector3.new(position.X, Config.RAFT_DECK_Y + 20, position.Z)
	return workspace:Raycast(origin, Vector3.new(0, -40, 0), params) ~= nil
end

local function onCast(player: Player, aim: any): (boolean, string?)
	if sessions[player] then
		return false, "busy"
	end
	local root = getRoot(player)
	if not root then
		return false, "dead"
	end
	if Config.FISH_NEEDS_ROD and InventoryService.Get(player, "FishingRod") < 1 then
		return false, "need a FishingRod (craft it: C)"
	end
	if typeof(aim) ~= "Vector3" or not (isFinite(aim.X) and isFinite(aim.Y) and isFinite(aim.Z)) then
		return false, "bad aim"
	end
	local flat = Vector3.new(aim.X - root.Position.X, 0, aim.Z - root.Position.Z)
	local dist = flat.Magnitude
	if dist < Config.FISH_CAST_MIN then
		return false, "too close"
	end
	if dist > Config.FISH_CAST_RANGE then
		-- Aiming past the range is normal: the bobber lands at full range in that direction.
		flat = flat.Unit * Config.FISH_CAST_RANGE
	end
	local landing =
		Vector3.new(root.Position.X + flat.X, Config.RAFT_DECK_Y + Config.FISH_BOBBER_OFFSET, root.Position.Z + flat.Z)
	if castLandsOnRaft(landing) then
		return false, "on raft"
	end
	local bobber, handAttachment = makeBobber(player, root, landing)
	local now = os.clock()
	local class = GearService.ClassOf(player)
	local biteMult = if class and class.BiteMult then class.BiteMult else 1 -- Fisher: bites come sooner
	local spot = spotAt(landing) -- the fishers' dock: more fish round it, so sooner bites and bigger fish
	local spotBite = spot and spot:GetAttribute("BiteMult")
	if typeof(spotBite) == "number" then
		biteMult *= spotBite
	end
	local spotBig = spot and spot:GetAttribute("Big")
	local biteAt = now + (Config.FISH_BITE_MIN + rng:NextNumber() * (Config.FISH_BITE_MAX - Config.FISH_BITE_MIN)) * biteMult
	sessions[player] = {
		state = "Waiting",
		bobber = bobber,
		handAttachment = handAttachment,
		biteAt = biteAt,
		biteEnds = biteAt + Config.FISH_BITE_WINDOW,
		fish = nil,
		pattern = nil,
		zone = 0.5,
		zoneTime = now,
		progress = Config.FISH_REEL_START,
		reelStart = 0,
		lastProgressSent = 0,
		big = if typeof(spotBig) == "number" then spotBig else nil,
	}
	return true, nil
end

-- How many fish this player has caught in all (logbook attributes "Fish_<name>").
local function totalCaught(player: Player): number
	local n = 0
	for name, v in player:GetAttributes() do
		if string.sub(name, 1, 5) == "Fish_" and typeof(v) == "number" then
			n += v
		end
	end
	return n
end

local function onHook(player: Player): (boolean, string?)
	local s = sessions[player]
	if not s then
		return false, "not fishing"
	end
	if s.state == "Waiting" then
		return false, "no bite yet"
	end
	if s.state ~= "Bite" then
		return false, "already reeling"
	end
	if os.clock() > s.biteEnds + 0.3 then -- (a little lag grace; the step loop re-bites after the window)
		return false, "too slow"
	end
	if s.easy == nil then
		s.easy = totalCaught(player) < Config.FISH_EASY.FirstCatches
	end
	local E = Config.FISH_EASY
	local fishName = pickFish(s.big)
	if not fishName then
		endSession(player, "got away")
		return false, "no fish"
	end
	local fish = fishTypes[fishName]
	local now = os.clock()
	local pattern = FishMotion.NewPattern(fish.Speed, rng, Config.FISH_FIGHT, Config.FISH_REEL_MAX_SECONDS)
	s.state = "Reeling"
	s.fish = fishName
	s.pattern = pattern
	s.zone = 0.5
	s.zoneTime = now
	s.progress = Config.FISH_REEL_START
	s.tension = 0
	s.zoneSize = math.min(E.ZoneMax, fish.Zone * (if s.easy then E.EasyZoneMult else E.ZoneMult))
	s.bobberHome = s.bobber.CFrame
	s.reelStart = now
	s.lastProgressSent = now
	s.bobber:SetAttribute("Bite", false)
	requestEvent:FireClient(player, "Reel", {
		pattern = pattern,
		zone = s.zoneSize,
		gain = Config.FISH_REEL_GAIN_PER_SEC * (if s.easy then E.EasyGainMult else 1),
		loss = if s.easy then 0 else fish.Loss * E.LossMult,
		floor = E.Floor,
		easy = s.easy == true, -- the client's zone drifts toward the fish (a helping hand)
		tensionRise = if s.easy then 0 else Config.FISH_FIGHT.TensionRise * E.TensionMult,
		start = Config.FISH_REEL_START,
		maxSeconds = Config.FISH_REEL_MAX_SECONDS,
		speed = fish.Speed, -- B-AI fishing fight: the client predicts tension with this (the server decides)
	})
	return true, nil
end

-- Not replied to: sent many times a second. Bad values are dropped; too-fast moves are clamped.
local function onZone(player: Player, centre: any)
	local s = sessions[player]
	if not s or s.state ~= "Reeling" or not s.fish then
		return
	end
	if typeof(centre) ~= "number" or not isFinite(centre) then
		return
	end
	local now = os.clock()
	local dt = now - s.zoneTime
	if dt < 0.5 / Config.FISH_ZONE_UPDATES_PER_SEC then
		return -- flooding
	end
	local half = fishTypes[s.fish].Zone / 2
	local wanted = math.clamp(centre, half, 1 - half)
	local maxMove = Config.FISH_ZONE_MAX_SPEED * dt + 0.02
	s.zone += math.clamp(wanted - s.zone, -maxMove, maxMove)
	s.zoneTime = now
end

local function onEat(player: Player, fishName: any): (boolean, string?, number?)
	if typeof(fishName) ~= "string" or fishTypes[fishName] == nil then
		return false, "not a fish", nil
	end
	if not getRoot(player) then
		return false, "dead", nil
	end
	local now = os.clock()
	if now - (lastEat[player] or 0) < Config.FISH_EAT_COOLDOWN then
		return false, "too fast", nil
	end
	if not InventoryService.Remove(player, fishName, 1) then
		return false, "none left", nil
	end
	lastEat[player] = now
	local food = fishTypes[fishName].Food
	local FoodService = require(script.Parent:WaitForChild("FoodService")) :: any
	FoodService.Eat(player, fishName, food) -- hunger plus a raw fish's heal
	return true, fishName, food
end

local function onRequest(player: Player, action: any, arg: any)
	if action == "Hold" then -- the rod in your hand while it is the picked tool (look only, ToolLookService)
		local on = arg == true and CanAct.Check(player) and InventoryService.Get(player, "FishingRod") >= 1
		ToolLookService.HoldRod(player, on)
		return
	end
	if action ~= "Cancel" and action ~= "Zone" and not CanAct.Check(player) then
		return -- down or dead: hands off (CanAct)
	end
	if action == "Zone" then
		onZone(player, arg)
		return
	end
	if action ~= "Cast" and action ~= "Hook" and action ~= "Cancel" and action ~= "Eat" then
		return
	end
	local now = os.clock()
	if now - (lastRequest[player] or 0) < Config.FISH_REQUEST_COOLDOWN then
		requestEvent:FireClient(player, action, false, "too fast")
		return
	end
	lastRequest[player] = now

	if action == "Cast" then
		requestEvent:FireClient(player, "Cast", onCast(player, arg))
	elseif action == "Hook" then
		requestEvent:FireClient(player, "Hook", onHook(player))
	elseif action == "Cancel" then
		if sessions[player] then
			endSession(player, "cancelled")
		end
	elseif action == "Eat" then
		requestEvent:FireClient(player, "Eat", onEat(player, arg))
	end
end

local function caught(player: Player, s: Session)
	local fishName = s.fish :: string
	endSession(player, nil)
	InventoryService.Add(player, fishName, 1)
	local key = LOG_PREFIX .. fishName
	local before = player:GetAttribute(key)
	local count = if typeof(before) == "number" then before else 0
	player:SetAttribute(key, count + 1)
	requestEvent:FireClient(player, "Caught", fishName, count == 0)
	RareFindService.Announce(player, fishName, count == 0)
	-- This run's fish for the recap card (RecapService): how many, and the rarest one.
	player:SetAttribute("RunFish", ((player:GetAttribute("RunFish") :: number?) or 0) + 1)
	local _, fishRank = RareFindService.GetRarity(fishName)
	if fishRank >= ((player:GetAttribute("RunBestFishRank") :: number?) or -1) then
		player:SetAttribute("RunBestFish", fishName)
		player:SetAttribute("RunBestFishRank", fishRank)
	end
	-- The crew's first big fish: a saved run flag on the raft; Fin's pool can show up now (Config.FIN.AfterFlag).
	local fin = (Config :: any).FIN
	local _, rank = RareFindService.GetRarity(fishName)
	if fin and rank >= (fin.BigFishRank or 2) then
		local raft = RaftService.GetPlayRaft(player)
		if raft and raft:GetAttribute("Seen_BigFish") ~= true then
			raft:SetAttribute("Seen_BigFish", true)
		end
	end
end

-- B-AI fishing fight (Config.FISH_FIGHT): during a pull the line strains if the zone stays on the fish, and the bobber
-- splashes and tugs (everyone sees it). Returns whether the fish is pulling now.
local function fight(s: Session, fish: FishType, t: number, inZone: boolean, dt: number): boolean
	local cfg = Config.FISH_FIGHT
	local pattern = s.pattern :: FishMotion.Pattern
	local pull, a = FishMotion.PullAt(pattern, t)
	local tension = s.tension or 0
	local rise = if s.easy then 0 else cfg.TensionRise * Config.FISH_EASY.TensionMult
	if pull and inZone then
		tension = math.min(tension + rise * fish.Speed * dt, 1)
	else
		tension = math.max(tension - cfg.TensionDrain * dt, 0)
	end
	s.tension = tension
	local splash = s.bobber:FindFirstChild("Splash")
	if splash and splash:IsA("ParticleEmitter") then
		splash.Enabled = pull ~= nil
	end
	s.bobber:SetAttribute("Pull", pull ~= nil)
	local home = s.bobberHome
	if home then
		if pull then
			local dip = cfg.BobberTug * math.sin(a * math.pi)
			s.bobber.CFrame = home * CFrame.new(math.sin(t * 31) * dip * 0.5, -dip, math.cos(t * 27) * dip * 0.5)
		else
			s.bobber.CFrame = home
		end
	end
	return pull ~= nil
end

local function step(dt: number)
	local now = os.clock()
	for player, s in sessions do
		local root = getRoot(player)
		if not root then
			endSession(player, "died")
			continue
		end
		local flat = Vector3.new(s.bobber.Position.X - root.Position.X, 0, s.bobber.Position.Z - root.Position.Z)
		if flat.Magnitude > Config.FISH_LINE_BREAK_DISTANCE then
			endSession(player, "line snapped")
			continue
		end

		if s.state == "Waiting" then
			if now >= s.biteAt then
				s.state = "Bite"
				s.bobber:SetAttribute("Bite", true)
				requestEvent:FireClient(player, "Bite")
			end
		elseif s.state == "Bite" then
			-- Kids (brother A 2026-12-12, his little brother gave up on fishing): a missed bite never ends the cast.
			-- First catches hook themselves; later a missed bite just comes back a moment later.
			if s.easy == nil then
				s.easy = totalCaught(player) < Config.FISH_EASY.FirstCatches
			end
			if s.easy and now >= s.biteAt + Config.FISH_EASY.AutoHookAfter then
				local ok = onHook(player)
				if ok then
					requestEvent:FireClient(player, "Hook", true)
				end
			elseif now > s.biteEnds then
				s.state = "Waiting"
				s.bobber:SetAttribute("Bite", false)
				s.biteAt = now + Config.FISH_EASY.RebiteSeconds
				s.biteEnds = s.biteAt + Config.FISH_BITE_WINDOW
				requestEvent:FireClient(player, "Rebite")
			end
		elseif s.state == "Reeling" and s.fish and s.pattern then
			local fish = fishTypes[s.fish]
			local t = now - s.reelStart
			local fishY = FishMotion.Position(s.pattern, t)
			local E = Config.FISH_EASY
			local inZone = FishMotion.InZone(fishY, s.zone, s.zoneSize or fish.Zone)
			if inZone then
				s.progress += Config.FISH_REEL_GAIN_PER_SEC * (if s.easy then E.EasyGainMult else 1) * dt
			elseif not s.easy then
				s.progress = math.max(E.Floor, s.progress - fish.Loss * E.LossMult * dt) -- never a fail spiral
			end
			local pulling = fight(s, fish, t, inZone, dt)
			if (s.tension or 0) >= 1 then
				-- a strong yank instead of a snapped line: some progress back, tension resets, keep going
				s.tension = 0
				s.progress = math.max(E.Floor, s.progress - E.YankLoss)
			end
			if s.progress >= 1 or (s.easy and t > Config.FISH_REEL_MAX_SECONDS) then
				caught(player, s)
			elseif t > Config.FISH_REEL_MAX_SECONDS then
				endSession(player, "got away")
			elseif now - s.lastProgressSent >= PROGRESS_SEND_INTERVAL then
				s.lastProgressSent = now
				requestEvent:FireClient(player, "Progress", s.progress, s.tension, pulling)
			end
		end
	end
end

function FishingService.IsFishing(player: Player): boolean
	return sessions[player] ~= nil
end

function FishingService.GetLogbook(player: Player): { [string]: number }
	local book = {}
	for name in fishTypes do
		local v = player:GetAttribute(LOG_PREFIX .. name)
		if typeof(v) == "number" and v > 0 then
			book[name] = v
		end
	end
	return book
end

function FishingService.SetLogbook(player: Player, book: { [string]: number })
	for name in fishTypes do
		local v = book[name]
		player:SetAttribute(LOG_PREFIX .. name, if typeof(v) == "number" and v > 0 and v % 1 == 0 then v else nil)
	end
end

function FishingService.Init()
	bobberFolder = Instance.new("Folder")
	bobberFolder.Name = "FishingBobbers"
	bobberFolder.Parent = workspace

	local remotes = ReplicatedStorage:FindFirstChild("Remotes")
	if not remotes then
		remotes = Instance.new("Folder")
		remotes.Name = "Remotes"
		remotes.Parent = ReplicatedStorage
	end
	requestEvent = Instance.new("RemoteEvent")
	requestEvent.Name = "FishingRequest"
	requestEvent.Parent = remotes
end

function FishingService.Start()
	requestEvent.OnServerEvent:Connect(onRequest)
	RunService.Heartbeat:Connect(step)
	Players.PlayerRemoving:Connect(function(player)
		endSession(player, nil)
		lastRequest[player] = nil
		lastEat[player] = nil
	end)
end

return FishingService
