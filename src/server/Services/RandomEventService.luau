--!strict
-- Random events (ideas.md #8, AI-picked; 2026-12-11 brother A "way more events"). Makes runs differ.
--
-- When (Config.EVENTS): at each dawn, EVENT_START_DELAY seconds in, every raft someone plays on (RaftService.GetPlayRaft)
-- looks at its leader's crew day (Player attribute "RunDay"). Something SMALL every SmallEvery days (from FirstDay on),
-- something BIG every BigEvery days (from BigFirstDay on); one event at a time per raft. Which: each raft has a
-- shuffled bag per size (raft attributes "EventBagSmall" / "EventBagBig", comma lists): the next kind that can run
-- comes out, and the bag is filled again only when it is empty, so no kind repeats until the others had a turn.
-- Raft attributes "EventNext" / "EventNextBig" (crew days), "EventLastDay" and "EventLastKind" hold the plan. Raft
-- attributes go into the run snapshot (ResumeService), so a resumed run keeps its bags. A new run (crew day below
-- EventLastDay) starts the plan again.
-- The new kinds (LowTide, ColdSnap, DriftHouse, RadioCall, JellyBloom, Gulls, OilSlick) run in SeaEventsService, and
-- 7 more (DropGoneWrong, TollBoat, LightFlyover, Waterspout, PowerBack, LouStuck, ParadeFloat) in SeaEventsMoreService
-- through it; the first three are here:
--   Fog    - thick fog rolls in (client) and EVENT_FOG_MIMICS mimics come out of it in daylight (MimicService).
--            Mimics still alive when the fog lifts sink away.
--   Storm  - dark sky and rain (client); every EVENT_STORM_WAVE_GAP s a wave hits one raft piece that is not the
--            core (RaftService.Damage). When it ends, EVENT_STORM_WASHUP pieces of debris wash up by the raft.
--   Tanker - a drifting fuel tanker passes the raft; EVENT_TANKER_CRATES loot crates float off it (debris item
--            "Crate", Weight 0). Hooking one gives EVENT_CRATE_LOOT and an Epic rare-find callout.
-- The event is written in the ship's log of everyone on the raft (ShipsLogService.AddEntry).
--
-- Player attributes (replicated): "ActiveEvent" = kind while the player's raft has an event (nil otherwise);
--   "EventKind" / "EventDay" = the latest event this run (SaveService clears them on a new run). A value whose
--   EventDay is past its RunDay (a new run) is cleared.
--
-- Remotes.RandomEvent is server -> client only: ("Warn", kind), ("Start", kind, seconds), ("Wave"),
--   ("Crate", lootTable), ("End", kind), plus SeaEventsService's ("Reward", items, at), ("Sting", at),
--   ("Flash", at, radius, safe), ("Need", item). Anything a client fires there is ignored.
--
-- Server API:
--   RandomEventService.Begin(raft, kind?): boolean  -- starts an event on that raft now (tests; ignores the plan)
--   RandomEventService.GetActive(raft): string?
--   RandomEventService.IsDone(player): boolean      -- had an event this run
--   RandomEventService.EventStarted / EventEnded   -- signals (raft, kind)
--
-- TODO(brother): event texts, odds and numbers are a first guess (Config "-- Random event"). Real tanker model,
-- rain/thunder sounds and a fog horn in docs/art-needed.md.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerStorage = game:GetService("ServerStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local DebrisService = require(script.Parent:WaitForChild("DebrisService")) :: any
local InventoryService = require(script.Parent:WaitForChild("InventoryService"))
local MimicService = require(script.Parent:WaitForChild("MimicService")) :: any
local RaftService = require(script.Parent:WaitForChild("RaftService"))
local ShipsLogService = require(script.Parent:WaitForChild("ShipsLogService")) :: any
local SeaEventsService = require(script.Parent:WaitForChild("SeaEventsService")) :: any

type Active = {
	raft: Model,
	kind: string,
	token: number,
	mimics: { Model },
	tanker: Model?,
	waves: number,
	crates: number,
	started: boolean, -- warning over, the event is on
	endsAt: number,
	sea: any?, -- SeaEventsService's own state for its kinds
}

local RandomEventService = {}

local startedEvent = Instance.new("BindableEvent")
local endedEvent = Instance.new("BindableEvent")
RandomEventService.EventStarted = startedEvent.Event
RandomEventService.EventEnded = endedEvent.Event

local CRATE_ITEM = "Crate"
local LOG_TEXT: { [string]: string } = {
	Fog = "Fog rolled in. Mimics came out of it.",
	Storm = "A storm hit the raft.",
	Tanker = "A fuel tanker drifted past. Crates floated off it.",
}
local E = Config.EVENTS :: any -- mixed tables (loot lists): read loosely
local OWN_KINDS: { [string]: boolean } = { Fog = true, Storm = true, Tanker = true }

local function known(kind: string): boolean
	return OWN_KINDS[kind] == true or SeaEventsService.Has(kind)
end

local remote: RemoteEvent
local folder: Folder
local active: { [Model]: Active } = {}
local tokenCount = 0
local dawnToken = 0
local rng = Random.new()

local function flat(v: Vector3): Vector3
	return Vector3.new(v.X, 0, v.Z)
end

local function currentDirection(): Vector3
	local d = flat(Config.DEBRIS_CURRENT_DIRECTION)
	return if d.Magnitude > 1e-3 then d.Unit else Vector3.new(1, 0, 0)
end

local function coreOf(raft: Model): Vector3
	return Vector3.new(
		(raft:GetAttribute("OriginX") :: number?) or 0,
		(raft:GetAttribute("OriginY") :: number?) or Config.RAFT_DECK_Y,
		(raft:GetAttribute("OriginZ") :: number?) or 0
	)
end

-- Players on a raft right now, and its leader (owner if here, else the first one).
local function playersOn(raft: Model): { Player }
	local list = {}
	for _, player in Players:GetPlayers() do
		if RaftService.GetPlayRaft(player) == raft then
			table.insert(list, player)
		end
	end
	return list
end

local function leaderOf(raft: Model, members: { Player }): Player?
	local userId = raft:GetAttribute("OwnerUserId")
	local owner = if typeof(userId) == "number" then Players:GetPlayerByUserId(userId) else nil
	if owner and table.find(members, owner) then
		return owner
	end
	return members[1]
end

local function isDone(player: Player): boolean
	local kind = player:GetAttribute("EventKind")
	local day = player:GetAttribute("EventDay")
	local runDay = player:GetAttribute("RunDay")
	return typeof(kind) == "string"
		and kind ~= ""
		and typeof(day) == "number"
		and typeof(runDay) == "number"
		and day <= runDay
end

-- A saved event from an earlier run (its day is past the run's day) no longer counts.
local function clearOldRun(player: Player)
	local day = player:GetAttribute("EventDay")
	local runDay = player:GetAttribute("RunDay")
	if typeof(day) == "number" and typeof(runDay) == "number" and day > runDay then
		player:SetAttribute("EventKind", nil)
		player:SetAttribute("EventDay", nil)
	end
end

-- Any kind, weighted (tests: the debug hook's "Start" without a kind).
local function pickKind(): string
	local list = {}
	for _, bag in { E.Small, E.Big } do
		for kind, weight in bag do
			for _ = 1, math.max(0, math.floor(weight)) do
				table.insert(list, kind)
			end
		end
	end
	return if #list > 0 then list[rng:NextInteger(1, #list)] else "Fog"
end

local function canRun(kind: string, raft: Model): boolean
	if OWN_KINDS[kind] then
		return true
	end
	return SeaEventsService.Has(kind) and SeaEventsService.CanRun(kind, raft)
end

-- A fresh bag: every kind of that size Weight times, shuffled; the last event never comes first again.
local function fillBag(weights: { [string]: number }, last: string?): { string }
	local list = {}
	for kind, weight in weights do
		if known(kind) then
			for _ = 1, math.max(0, math.floor(weight)) do
				table.insert(list, kind)
			end
		end
	end
	for i = #list, 2, -1 do
		local j = rng:NextInteger(1, i)
		list[i], list[j] = list[j], list[i]
	end
	if #list > 1 and list[1] == last then
		local j = rng:NextInteger(2, #list)
		list[1], list[j] = list[j], list[1]
	end
	return list
end

-- The next kind out of the raft's bag (size "Small" or "Big") that can run now, and the bag left after it. A kind
-- that can't run right now (no helper left for a radio call) keeps its place for next time. Nothing is saved here.
local function pickFromBag(raft: Model, size: string): (string?, { string })
	local weights: { [string]: number } = if size == "Big" then E.Big else E.Small
	local list = {}
	for _, kind in string.split(tostring(raft:GetAttribute("EventBag" .. size) or ""), ",") do
		if kind ~= "" and weights[kind] and known(kind) then
			table.insert(list, kind)
		end
	end
	local lastKind = raft:GetAttribute("EventLastKind")
	local last = if typeof(lastKind) == "string" then lastKind else nil
	for round = 1, 2 do
		if #list == 0 or round == 2 then
			-- empty, or nothing left in it can run now: a fresh bag (the stuck ones lose this turn)
			list = fillBag(weights, last)
		end
		for i, kind in list do
			if canRun(kind, raft) then
				table.remove(list, i)
				return kind, list
			end
		end
	end
	return nil, list
end

local function tell(raft: Model, ...: any)
	for _, player in playersOn(raft) do
		remote:FireClient(player, ...)
	end
end

local function stillOn(a: Active, token: number): boolean
	return active[a.raft] == a and a.token == token and a.raft.Parent ~= nil
end

-- Fog --------------------------------------------------------------------

local function runFog(a: Active, token: number)
	for i = 1, Config.EVENT_FOG_MIMICS do
		if not stillOn(a, token) then
			return
		end
		local model = MimicService.SpawnAt(a.raft)
		if model then
			table.insert(a.mimics, model)
		end
		if i < Config.EVENT_FOG_MIMICS then
			task.wait(Config.EVENT_FOG_MIMIC_GAP)
		end
	end
end

-- Storm ------------------------------------------------------------------

-- A floor on the raft's edge (brother A 2026-12-10: "no water gets on the raft, only splashes on the edges").
local function randomPiece(raft: Model): BasePart?
	local Light = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Light")) :: any
	local pieces = {}
	for _, child in Light.EdgePieces(raft) do
		if child:GetAttribute("PieceType") ~= "Core" then
			table.insert(pieces, child)
		end
	end
	return if #pieces > 0 then pieces[rng:NextInteger(1, #pieces)] else nil
end

local function runStorm(a: Active, token: number)
	local waves = math.floor(Config.EVENT_STORM_SECONDS / Config.EVENT_STORM_WAVE_GAP)
	for _ = 1, waves do
		task.wait(Config.EVENT_STORM_WAVE_GAP)
		if not stillOn(a, token) then
			return
		end
		local piece = randomPiece(a.raft)
		local at: Vector3? = nil
		if piece then
			local gx = piece:GetAttribute("GridX")
			local gz = piece:GetAttribute("GridZ")
			if typeof(gx) == "number" and typeof(gz) == "number" then
				RaftService.Damage(a.raft, gx, gz, Config.EVENT_STORM_WAVE_DAMAGE)
			end
			-- The splash is on the outside of that floor, away from the core.
			local ox, oz = a.raft:GetAttribute("OriginX"), a.raft:GetAttribute("OriginZ")
			local out = Vector3.new(piece.Position.X - ((ox :: number?) or 0), 0, piece.Position.Z - ((oz :: number?) or 0))
			out = if out.Magnitude > 1e-3 then out.Unit else Vector3.new(1, 0, 0)
			at = piece.Position + out * (piece.Size.X / 2 + 1)
		end
		a.waves += 1
		tell(a.raft, "Wave", at)
	end
end

local function washUp(raft: Model)
	local dir = currentDirection()
	local side = Vector3.new(-dir.Z, 0, dir.X)
	for _ = 1, Config.EVENT_STORM_WASHUP do
		local offset = -dir * rng:NextNumber(15, 35) + side * rng:NextNumber(-20, 20)
		pcall(DebrisService.Spawn, raft, nil, offset)
	end
end

-- Tanker -----------------------------------------------------------------

local function makeTanker(): Model
	local model = Instance.new("Model")
	model.Name = "Tanker"
	local function part(name: string, size: Vector3, offset: Vector3, color: Color3, material: Enum.Material): Part
		local p = Instance.new("Part")
		p.Name = name
		p.Size = size
		p.CFrame = CFrame.new(offset)
		p.Color = color
		p.Material = material
		p.Anchored = true
		p.CanCollide = false
		p.CanTouch = false
		p.CanQuery = false
		p.Parent = model
		return p
	end
	local hull = part("Hull", Vector3.new(110, 16, 24), Vector3.new(0, 2, 0), Color3.fromRGB(120, 40, 35), Enum.Material.CorrodedMetal)
	part("Deck", Vector3.new(108, 1, 22), Vector3.new(0, 10.5, 0), Color3.fromRGB(70, 75, 70), Enum.Material.DiamondPlate)
	part("Bridge", Vector3.new(14, 14, 18), Vector3.new(-42, 18, 0), Color3.fromRGB(215, 215, 205), Enum.Material.Metal)
	part("Stack", Vector3.new(5, 10, 5), Vector3.new(-46, 30, 0), Color3.fromRGB(30, 30, 30), Enum.Material.Metal)
	for i = -1, 1 do
		part("Tank" .. (i + 2), Vector3.new(16, 6, 16), Vector3.new(i * 24 + 10, 14, 0), Color3.fromRGB(180, 180, 175), Enum.Material.Metal)
	end
	model.PrimaryPart = hull
	return model
end

local function runTanker(a: Active, token: number)
	local raft = a.raft
	local dir = currentDirection()
	local side = Vector3.new(-dir.Z, 0, dir.X)
	if rng:NextNumber() < 0.5 then
		side = -side
	end
	local core = coreOf(raft)
	local half = Config.EVENT_TANKER_PASS_LENGTH / 2
	local base = Vector3.new(core.X, Config.RAFT_DECK_Y, core.Z) + side * Config.EVENT_TANKER_DISTANCE
	local from = base - dir * half
	local to = base + dir * half

	local tanker = makeTanker()
	tanker:PivotTo(CFrame.lookAt(from, from + dir) * CFrame.Angles(0, math.pi / 2, 0))
	tanker:SetAttribute("RaftName", raft.Name)
	tanker.Parent = folder
	a.tanker = tanker

	local seconds = Config.EVENT_TANKER_SECONDS
	-- Crates drop while the tanker is up-current of the raft (along = -EVENT_CRATE_UPSTREAM .. 0), so each one
	-- drifts past the raft with the current instead of spawning past the despawn line.
	local n = Config.EVENT_TANKER_CRATES
	local crateAt = {}
	for i = 1, n do
		crateAt[i] = -Config.EVENT_CRATE_UPSTREAM * (1 - (i - 1) / math.max(n - 1, 1))
	end
	local start = os.clock()
	local nextCrate = 1
	while stillOn(a, token) do
		local t = os.clock() - start
		if t >= seconds then
			break
		end
		local pos = from:Lerp(to, t / seconds)
		tanker:PivotTo(CFrame.lookAt(pos, pos + dir) * CFrame.Angles(0, math.pi / 2, 0))
		local along = (t / seconds) * 2 * half - half
		if nextCrate <= #crateAt and along >= crateAt[nextCrate] then
			nextCrate += 1
			-- Pushed off the deck toward the raft, so it drifts past within hook range.
			local spot = dir * along + side * Config.EVENT_CRATE_SIDE
			local ok, crate = pcall(DebrisService.Spawn, raft, CRATE_ITEM, spot)
			if ok and crate then
				crate.Size = Vector3.new(3, 2, 3)
				crate.Color = Color3.fromRGB(200, 120, 40)
				crate.Material = Enum.Material.WoodPlanks
				a.crates += 1
			end
		end
		task.wait(0.1)
	end
end

local function onCrateCaught(player: Player, _amount: number, _part: BasePart): number
	local got = {}
	for item, amount in Config.EVENT_CRATE_LOOT do
		local added = InventoryService.Add(player, item, amount)
		if added > 0 then
			got[item] = added
		end
	end
	remote:FireClient(player, "Crate", got)
	return 1
end

-- Start / end ------------------------------------------------------------

local function finish(a: Active)
	if active[a.raft] ~= a then
		return
	end
	active[a.raft] = nil
	for _, model in a.mimics do
		if model.Parent then
			MimicService.Remove(model)
		end
	end
	if a.tanker then
		a.tanker:Destroy()
	end
	if a.sea then
		pcall(SeaEventsService.Cleanup, a.sea)
	end
	if a.kind == "Storm" and a.raft.Parent then
		washUp(a.raft)
	end
	for _, player in Players:GetPlayers() do
		if player:GetAttribute("ActiveEvent") ~= nil and RaftService.GetPlayRaft(player) == a.raft then
			player:SetAttribute("ActiveEvent", nil)
			remote:FireClient(player, "End", a.kind)
		end
	end
	endedEvent:Fire(a.raft, a.kind)
end

local function durationOf(kind: string): number
	if kind == "Fog" then
		return Config.EVENT_FOG_SECONDS
	elseif kind == "Storm" then
		return Config.EVENT_STORM_SECONDS
	elseif kind == "Tanker" then
		return Config.EVENT_TANKER_SECONDS
	end
	return SeaEventsService.Seconds(kind)
end

local function start(raft: Model, kind: string): boolean
	if active[raft] or not raft.Parent or not known(kind) then
		return false
	end
	local members = playersOn(raft)
	if #members == 0 then
		return false
	end
	tokenCount += 1
	local a: Active = {
		raft = raft,
		kind = kind,
		token = tokenCount,
		mimics = {},
		tanker = nil,
		waves = 0,
		crates = 0,
		started = false,
		endsAt = 0,
	}
	local token = a.token
	active[raft] = a

	-- Mark the run's latest event, for everyone on this raft.
	for _, player in members do
		local day = player:GetAttribute("RunDay")
		player:SetAttribute("EventKind", kind)
		player:SetAttribute("EventDay", if typeof(day) == "number" then day else 1)
	end
	raft:SetAttribute("EventLastKind", kind)
	startedEvent:Fire(raft, kind)

	task.spawn(function()
		-- A fog morning is an eerie calm (Config.FOG_DAY): nothing starts until the fog lifts.
		while workspace:GetAttribute("FogDay") == true and stillOn(a, token) do
			task.wait(2)
		end
		if not stillOn(a, token) then
			return
		end
		-- some events wait for their hour (the jelly bloom comes at dusk)
		if not OWN_KINDS[kind] then
			SeaEventsService.WaitForStart(kind, function(): boolean
				return stillOn(a, token)
			end)
			if not stillOn(a, token) then
				return
			end
		end
		for _, player in playersOn(raft) do
			ShipsLogService.AddEntry(player, LOG_TEXT[kind] or SeaEventsService.LogText(kind) or kind)
		end
		tell(raft, "Warn", kind)
		task.wait(Config.EVENT_WARNING_SECONDS)
		if not stillOn(a, token) then
			return
		end
		local seconds = durationOf(kind)
		a.started = true
		a.endsAt = os.clock() + seconds
		for _, player in playersOn(raft) do
			player:SetAttribute("ActiveEvent", kind)
			remote:FireClient(player, "Start", kind, seconds)
		end
		if OWN_KINDS[kind] then
			local runner = if kind == "Fog" then runFog elseif kind == "Storm" then runStorm else runTanker
			task.spawn(runner, a, token)
		else
			local ctx = {
				raft = raft,
				kind = kind,
				folder = folder,
				seconds = seconds,
				parts = {} :: { Instance },
				alive = function(): boolean
					return stillOn(a, token)
				end,
				tell = function(...: any)
					tell(raft, ...)
				end,
				tellOne = function(player: Player, ...: any)
					remote:FireClient(player, ...)
				end,
				members = function(): { Player }
					return playersOn(raft)
				end,
				done = function() -- the event ended early (crate opened, helper saved, slick lit...)
					if active[raft] == a and a.token == token then
						finish(a)
					end
				end,
			}
			a.sea = ctx
			task.spawn(SeaEventsService.Run, ctx)
		end
		task.wait(seconds)
		if active[raft] == a and a.token == token then
			finish(a)
		end
	end)
	return true
end

local function gap(range: { number }): number
	local lo = math.floor(range[1])
	return rng:NextInteger(lo, math.max(lo, math.floor(range[2])))
end

-- The raft's plan for this crew day: set from Config.EVENTS the first time, after a new run, or when it is off.
local function plan(raft: Model, day: number): (number, number)
	local last = raft:GetAttribute("EventLastDay")
	local nextSmall = raft:GetAttribute("EventNext")
	local nextBig = raft:GetAttribute("EventNextBig")
	local stale = typeof(last) == "number" and last > day -- a new run started on this raft
	if stale then
		raft:SetAttribute("EventLastDay", nil)
		raft:SetAttribute("EventBagSmall", nil)
		raft:SetAttribute("EventBagBig", nil)
		raft:SetAttribute("EventLastKind", nil)
	end
	local small = if typeof(nextSmall) == "number" and not stale and nextSmall <= day + E.SmallEvery[2]
		then nextSmall
		else math.max(E.FirstDay, day)
	local big = if typeof(nextBig) == "number" and not stale and nextBig <= day + E.BigEvery[2]
		then nextBig
		else math.max(E.BigFirstDay, day + 1)
	if small ~= nextSmall then
		raft:SetAttribute("EventNext", small)
	end
	if big ~= nextBig then
		raft:SetAttribute("EventNextBig", big)
	end
	return small, big
end

-- At each dawn: a big event when one is due, else a small one when one is due (one at a time per raft).
local function dawnCheck(): number
	local started = 0
	local seen: { [Model]: boolean } = {}
	for _, player in Players:GetPlayers() do
		clearOldRun(player)
		local raft = RaftService.GetPlayRaft(player)
		if raft and raft.Parent and not seen[raft] and not active[raft] and player:GetAttribute("InLobby") ~= true then
			seen[raft] = true
			local members = playersOn(raft)
			local leader = leaderOf(raft, members)
			local day = leader and leader:GetAttribute("RunDay")
			if leader and leader:GetAttribute("DataLoaded") == true and typeof(day) == "number" then
				local nextSmall, nextBig = plan(raft, day)
				local size = if day >= nextBig then "Big" elseif day >= nextSmall then "Small" else nil
				if size then
					local kind, rest = pickFromBag(raft, size)
					if kind and start(raft, kind) then
						started += 1
						raft:SetAttribute("EventBag" .. size, table.concat(rest, ","))
						raft:SetAttribute("EventLastDay", day)
						if size == "Big" then
							raft:SetAttribute("EventNextBig", day + gap(E.BigEvery))
							raft:SetAttribute("EventNext", math.max(nextSmall, day + 1)) -- never two in one day
						else
							raft:SetAttribute("EventNext", day + gap(E.SmallEvery))
						end
					end
				end
			end
		end
	end
	return started
end

local function onNightChanged()
	dawnToken += 1
	local token = dawnToken
	if workspace:GetAttribute("IsNight") == false then
		task.delay(Config.EVENT_START_DELAY, function()
			if token == dawnToken and workspace:GetAttribute("IsNight") == false then
				dawnCheck()
			end
		end)
	end
end

-- Keeps "ActiveEvent" right for players who join or leave a raft mid-event; ends events on empty rafts.
local function refresh()
	for raft, a in active do
		if not raft.Parent or #playersOn(raft) == 0 then
			finish(a)
		end
	end
	for _, player in Players:GetPlayers() do
		local raft = RaftService.GetPlayRaft(player)
		local a = if raft then active[raft] else nil
		local kind = if a and a.started then a.kind else nil
		if player:GetAttribute("ActiveEvent") ~= kind then
			player:SetAttribute("ActiveEvent", kind)
			if a and kind then
				remote:FireClient(player, "Start", kind, math.max(0, a.endsAt - os.clock())) -- joined mid-event
			end
		end
	end
end

-- Studio-only test hook: ServerStorage.RandomEventServiceDebug:Invoke(command, player?, kind?)
--   ("Start", player, kind?) / ("End", player) / ("Check") / ("State", player)
local function makeStudioDebugHook()
	local hook = Instance.new("BindableFunction")
	hook.Name = "RandomEventServiceDebug"
	hook.OnInvoke = function(command: string, player: any, kind: any): any
		local raft = if typeof(player) == "Instance" and player:IsA("Player") then RaftService.GetPlayRaft(player) else nil
		if command == "Start" and raft then
			return start(raft, if typeof(kind) == "string" then kind else pickKind())
		elseif command == "End" and raft then
			local a = active[raft]
			if a then
				finish(a)
				return true
			end
			return false
		elseif command == "Check" then
			return dawnCheck()
		elseif command == "State" and raft then
			local a = active[raft]
			return {
				active = a and a.kind,
				waves = a and a.waves,
				crates = a and a.crates,
				mimics = a and #a.mimics,
				bagSmall = raft:GetAttribute("EventBagSmall"),
				bagBig = raft:GetAttribute("EventBagBig"),
				nextSmall = raft:GetAttribute("EventNext"),
				nextBig = raft:GetAttribute("EventNextBig"),
				eventKind = player:GetAttribute("EventKind"),
				eventDay = player:GetAttribute("EventDay"),
				done = isDone(player),
			}
		end
		return nil
	end
	hook.Parent = ServerStorage
end

-- Public API ---------------------------------------------------------------

function RandomEventService.Begin(raft: Model, kind: string?): boolean
	return start(raft, kind or pickKind())
end

function RandomEventService.GetActive(raft: Model): string?
	local a = active[raft]
	return a and a.kind
end

function RandomEventService.IsDone(player: Player): boolean
	return isDone(player)
end

function RandomEventService.Init()
	folder = Instance.new("Folder")
	folder.Name = "RandomEvents"
	folder.Parent = workspace

	local remotes = ReplicatedStorage:FindFirstChild("Remotes")
	if not remotes then
		remotes = Instance.new("Folder")
		remotes.Name = "Remotes"
		remotes.Parent = ReplicatedStorage
	end
	remote = Instance.new("RemoteEvent")
	remote.Name = "RandomEvent"
	remote.Parent = remotes
end

function RandomEventService.Start()
	remote.OnServerEvent:Connect(function() end) -- server -> client only; ignore anything a client sends
	DebrisService.SetCatchHandler(CRATE_ITEM, onCrateCaught)
	workspace:GetAttributeChangedSignal("IsNight"):Connect(onNightChanged)
	if RunService:IsStudio() then
		makeStudioDebugHook()
	end
	task.spawn(function()
		while true do
			task.wait(1)
			refresh()
		end
	end)
end

return RandomEventService
