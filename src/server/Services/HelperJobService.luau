--!strict
-- Saved helpers work your base (brother A 2026-12-10: "shops shouldn't be from missing NPCs, they are only to work
-- base; you interact with them by upgrading them; they only work with what you give, so they can't craft or build
-- unless max level, and have build limit and crafting limits"). Tunables: Config.HELPER_JOBS.
--
-- Each saved helper's crew model (workspace.Camps, attribute "Crew" = name) keeps:
--   Level (1..3), Box (how much of their Needs they hold), BoxMax, Made (Max things made today), MadeDay.
-- Their job runs every Seconds[level] while the box has Use left and it helps someone; each run takes Use from the
-- box. Only at level 3 do they also make Max.Makes (Max.Use from the box) up to Max.PerDay times a server day.
-- Food and drinks are put down next to the helper (CarryService "Eat"/"Drink" things): you tap them yourself.
--
-- Remotes.Helper  server -> client: ("Open", crewModel) when you press the helper's prompt; ("Result", ok, text)
--                 client -> server: ("Give", crewModel) | ("Upgrade", crewModel)
-- The server checks: in the raft owner's crew, alive and near the helper, has the items / coins.
-- The crew model also gets "JobPop" = "<icon>|<sound>|<userId,userId>|<n>" each time (HelperJobs.client pops it).
-- Grab from the water (HELPER_JOBS.Grab): an idle helper with a grab job nets a floating material onto the deck
-- ("GrabPop" attribute, see grab()).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local CrewService = require(script.Parent:WaitForChild("CrewService"))
local CampService = require(script.Parent:WaitForChild("CampService"))
local RaftService = require(script.Parent:WaitForChild("RaftService"))
local SurvivalService = require(script.Parent:WaitForChild("SurvivalService"))
local InventoryService = require(script.Parent:WaitForChild("InventoryService"))
local DebrisService = require(script.Parent:WaitForChild("DebrisService"))

local HelperJobService = {}

local C = (Config :: any).HELPER_JOBS
local G = C and C.Grab -- grab from the water (see grab() below)
local lastGrab: { [Instance]: number } = {}
local grabbing: { [Instance]: boolean } = {}
local idle: { [Instance]: boolean } = {} -- their last job turn found nothing to do
local grabPops = 0
local lastRun: { [Model]: number } = {}
local lastMax: { [Model]: number } = {}
local lastAsk: { [Player]: number } = {}
local lastWake: { [Instance]: number } = {}
local pops = 0
local helperEvent: RemoteEvent

local function ownerOf(raft: Model): Player?
	local id = raft:GetAttribute("OwnerUserId")
	return if typeof(id) == "number" then Players:GetPlayerByUserId(id) else nil
end

local function rootOf(p: Player): BasePart?
	local char = p.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	return if hum and root and hum.Health > 0 then root else nil
end

-- Crew members of the raft's owner who are alive and near the helper.
local function nearCrew(raft: Model, at: Vector3): { Player }
	local owner = ownerOf(raft)
	if not owner then
		return {}
	end
	local out = {}
	for _, p in CrewService.GetMembers(owner) do
		local root = rootOf(p)
		if root and (root.Position - at).Magnitude <= C.Range then
			table.insert(out, p)
		end
	end
	return out
end

local function below(p: Player, attr: string, max: number, frac: number): boolean
	local v = p:GetAttribute(attr)
	return typeof(v) == "number" and v < max * frac
end

local function level(crew: Instance): number
	local l = crew:GetAttribute("Level")
	return if typeof(l) == "number" then math.clamp(l, 1, C.Levels) else 1
end

local function box(crew: Instance): number
	local b = crew:GetAttribute("Box")
	return if typeof(b) == "number" then b else 0
end

local function setUp(crew: Instance)
	if crew:GetAttribute("Level") == nil then
		crew:SetAttribute("Level", 1)
		crew:SetAttribute("Box", 0)
		crew:SetAttribute("Made", 0)
	end
	crew:SetAttribute("BoxMax", C.Box[level(crew)])
	local day = workspace:GetAttribute("ServerDay")
	if crew:GetAttribute("MadeDay") ~= day then
		crew:SetAttribute("MadeDay", day)
		crew:SetAttribute("Made", 0)
	end
end

local function useBox(crew: Instance, n: number): boolean
	local b = box(crew)
	if b < n then
		return false
	end
	crew:SetAttribute("Box", b - n)
	return true
end

-- How many of a helper's Needs the player has ("Fish" = any fish).
local function have(player: Player, need: string): number
	if need ~= "Fish" then
		return InventoryService.Get(player, need)
	end
	local n = 0
	for name in Config.FISH_TYPES do
		n += InventoryService.Get(player, name)
	end
	return n
end

-- Takes n of the Needs from the bag (fish: the smallest first). Returns how many it took.
local function take(player: Player, need: string, n: number): number
	if need ~= "Fish" then
		local got = math.min(n, InventoryService.Get(player, need))
		if got > 0 and InventoryService.Remove(player, need, got) then
			return got
		end
		return 0
	end
	local list = {}
	for name, info in Config.FISH_TYPES do
		if InventoryService.Get(player, name) > 0 then
			table.insert(list, { name = name, food = info.Food })
		end
	end
	table.sort(list, function(a, b)
		return a.food < b.food
	end)
	local got = 0
	for _, e in list do
		while got < n and InventoryService.Get(player, e.name) > 0 and InventoryService.Remove(player, e.name, 1) do
			got += 1
		end
	end
	return got
end

-- Put food or a drink down next to the helper (tap it to eat / drink).
local function putDown(raft: Model, npc: Model, item: string, attr: string, amount: number)
	local CarryService = require(script.Parent:WaitForChild("CarryService")) :: any
	local cf = npc:GetPivot()
	local at = (cf * CFrame.new(math.random(-15, 15) / 10, 0, -2.5)).Position
	local thing = CarryService.Spawn(raft, item, 1, at)
	thing:SetAttribute(attr, amount)
	thing:SetAttribute("MadeBy", npc:GetAttribute("HelperName"))
end

-- Food / drinks from this helper still lying there (they don't make a pile).
local function waiting(raft: Model, npc: Model): number
	local loose = workspace:FindFirstChild("Loose")
	local n = 0
	for _, p in if loose then loose:GetChildren() else {} do
		if p:GetAttribute("RaftName") == raft.Name and p:GetAttribute("MadeBy") == npc:GetAttribute("HelperName") then
			n += 1
		end
	end
	return n
end

-- Does the job once. Returns who it helped (empty = nothing to do).
local function work(crew: Instance, raft: Model, npc: Model, job: any): { Player }
	local lv = level(crew)
	local amount = job.Amount[lv]
	local at = npc:GetPivot().Position
	local helped = {}
	if box(crew) < job.Use then
		return helped
	end
	if job.Kind == "Mend" then
		if RaftService.Mend(raft, amount) then
			useBox(crew, job.Use)
			helped = nearCrew(raft, at)
			local owner = ownerOf(raft)
			if #helped == 0 and owner then
				table.insert(helped, owner)
			end
		end
		return helped
	elseif job.Kind == "Fuel" then
		-- He walks a log from his box over and tosses it in (SupplyBenchService.HelperStoke: the same flare-up a
		-- player's throw gets). No pop here: the fire's flare is the feedback, and he isn't idle while he walks.
		local SupplyBenchService = require(script.Parent:WaitForChild("SupplyBenchService")) :: any
		if SupplyBenchService.HelperStoke(raft, npc, amount, job.Below) then
			useBox(crew, job.Use)
		end
		return helped
	elseif job.Kind == "Fish" then
		local owner = ownerOf(raft)
		local fish = job.Fish[math.random(1, #job.Fish)]
		if owner and InventoryService.HasRoom(owner, fish) and InventoryService.Add(owner, fish, amount) > 0 then
			useBox(crew, job.Use)
			table.insert(helped, owner)
		end
		return helped
	end
	local hungry = {}
	for _, p in nearCrew(raft, at) do
		if job.Kind == "Heal" then
			local hum = (p.Character :: Model):FindFirstChildOfClass("Humanoid") :: Humanoid
			if hum.Health < hum.MaxHealth * job.Below then
				hum.Health = math.min(hum.Health + amount, hum.MaxHealth)
				table.insert(helped, p)
			end
		elseif job.Kind == "Food" and below(p, "Hunger", Config.MAX_HUNGER, job.Below) then
			table.insert(hungry, p)
		elseif job.Kind == "Drink" and below(p, "Thirst", Config.MAX_THIRST, job.Below) then
			table.insert(hungry, p)
		end
	end
	if job.Kind == "Heal" then
		if #helped > 0 then
			useBox(crew, job.Use)
		end
		return helped
	end
	-- Food / Drink: one thing for each hungry person, minus what is still lying there.
	local want = #hungry - waiting(raft, npc)
	if want <= 0 then
		return helped
	end
	useBox(crew, job.Use)
	local n = 1
	if job.Kind == "Food" and lv >= C.Levels and (crew:GetAttribute("Made") :: number) < job.Max.PerDay then
		n = math.min(2, want) -- max level: two bowls from one fish
		if n > 1 then
			crew:SetAttribute("Made", (crew:GetAttribute("Made") :: number) + 1)
		end
	end
	for _ = 1, n do
		if job.Kind == "Food" then
			putDown(raft, npc, "Stew", "Eat", amount)
		else
			putDown(raft, npc, "Cup", "Drink", amount)
		end
	end
	return hungry
end

-- Level 3 only: make one Max thing if the day's limit and the box allow it.
local function makeMax(crew: Instance, raft: Model, npc: Model, job: any): boolean
	local m = job.Max
	if level(crew) < C.Levels or m.Makes == "Stew" or (crew:GetAttribute("Made") :: number) >= m.PerDay or box(crew) < m.Use then
		return false
	end
	local owner = ownerOf(raft)
	local ok = false
	if m.Makes == "Floor" then
		ok = RaftService.AddFloor(raft) ~= nil
	elseif m.Makes == "MegaCup" then
		putDown(raft, npc, "MegaCup", "Drink", Config.DRINK_ITEMS.MegaCup.Thirst)
		ok = true
	elseif owner and m.Makes == "Medkit" then
		if InventoryService.Get(owner, "Medkit") < Config.MEDKIT_MAX and InventoryService.HasRoom(owner, "Medkit") then
			ok = InventoryService.Add(owner, "Medkit", 1) > 0
		end
	elseif owner and InventoryService.HasRoom(owner, m.Makes) then
		ok = InventoryService.Add(owner, m.Makes, 1) > 0
	end
	if ok then
		useBox(crew, m.Use)
		crew:SetAttribute("Made", (crew:GetAttribute("Made") :: number) + 1)
	end
	return ok
end

local function popFor(crew: Instance, npc: Model, icon: string, sound: string, pose: string, helped: { Player })
	local ids = {}
	for _, p in helped do
		table.insert(ids, tostring(p.UserId))
	end
	pops += 1
	crew:SetAttribute("JobPop", `{icon}|{sound}|{table.concat(ids, ",")}|{pops}`)
	CampService.Pose(npc, pose)
	task.delay(1.6, function()
		if npc.Parent and npc:GetAttribute("Busy") ~= true then -- (not while out grabbing / tidying)
			CampService.Pose(npc, "Idle")
		end
	end)
end

local function crewParts(crew: Instance): (any, Model?, Model?)
	local who = crew:GetAttribute("Crew")
	local job = typeof(who) == "string" and C.Jobs[who] or nil
	local npc = crew:FindFirstChild("Helper") :: Model?
	local rafts = workspace:FindFirstChild("Rafts")
	local raft = rafts and rafts:FindFirstChild(tostring(crew:GetAttribute("RaftName"))) :: Model?
	return job, npc, raft
end

-- Grab from the water (Config.HELPER_JOBS.Grab; brother A's queue "workers grab things from the water"). A free helper
-- with a fitting job walks to the deck edge nearest a floating material, casts their net, pulls it in (a line to it,
-- it flies to their feet) and puts it down on the deck: the deck tidy (SupplyBenchService) carries it to the store,
-- or a player grabs it. Crew model attribute "GrabPop" = "<item>|<x>,<y>,<z>|<n>|<counter>": HelperJobs.client pops
-- the item with a sparkle there. NPC attribute "Busy" while out, so the deck tidy and the turn-to-player leave them be.
local function isMaterial(item: string): boolean
	return Config.HAND_CATCH[item] == true
end

-- The last spot with raft under it going from `from` toward `to` (the deck edge), or nil if the raft isn't under them.
local function edgeToward(raft: Model, from: Vector3, to: Vector3): Vector3?
	local flat = Vector3.new(to.X - from.X, 0, to.Z - from.Z)
	if flat.Magnitude < 1 then
		return nil
	end
	local dir = flat.Unit
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { raft }
	local last: Vector3? = nil
	for d = 0, G.MaxWalk do
		local p = from + dir * d
		if not workspace:Raycast(p + Vector3.new(0, 6, 0), Vector3.new(0, -14, 0), params) then
			break
		end
		last = p
	end
	if last and (last - from).Magnitude > 1.5 then
		return last - dir * 1 -- a step back from the very edge
	end
	return last
end

local function walk(npc: Model, to: Vector3)
	local start = npc:GetPivot().Position
	local flat = Vector3.new(to.X - start.X, 0, to.Z - start.Z)
	if flat.Magnitude < 0.3 then
		return
	end
	local face = CFrame.lookAt(start, start + flat.Unit)
	local t0, seconds = os.clock(), flat.Magnitude / G.Walk
	while npc.Parent do
		local a = math.min(1, (os.clock() - t0) / seconds)
		npc:PivotTo(face + flat * a)
		if a >= 1 then
			break
		end
		task.wait()
	end
end

-- Their grabs still lying on the deck (they stop when MaxLying are waiting).
local function grabsLying(raft: Model, npc: Model): number
	local loose = workspace:FindFirstChild("Loose")
	local n = 0
	for _, p in if loose then loose:GetChildren() else {} do
		if p:GetAttribute("RaftName") == raft.Name and p:GetAttribute("GrabbedBy") == npc:GetAttribute("HelperName") then
			n += 1
		end
	end
	return n
end

-- The net line: a rope from the helper's hand to the thing being pulled in.
local function netLine(npc: Model, thing: BasePart): Beam?
	local hand = npc:FindFirstChild("RightHand") or npc:FindFirstChild("Right Arm") or npc:FindFirstChild("Head")
	if not (hand and hand:IsA("BasePart")) then
		return nil
	end
	local a0 = Instance.new("Attachment")
	a0.Name = "NetLineA"
	a0.Parent = hand
	local a1 = Instance.new("Attachment")
	a1.Parent = thing
	local beam = Instance.new("Beam")
	beam.Attachment0, beam.Attachment1 = a0, a1
	beam.Width0, beam.Width1 = 0.15, 0.15
	beam.Color = ColorSequence.new(Color3.fromRGB(230, 205, 150))
	beam.FaceCamera = true
	beam.CurveSize0 = -1.5 -- a little sag
	beam.Parent = thing
	beam.Destroying:Once(function()
		a0:Destroy()
	end)
	return beam
end

local function grab(crew: Instance, raft: Model, npc: Model): boolean
	local home = npc:GetPivot()
	local found = DebrisService.FindNearest(home.Position, G.Range, isMaterial)
	if not found then
		return false
	end
	local target = found :: BasePart
	local edge = edgeToward(raft, home.Position, target.Position)
	local flatGap = edge and Vector3.new(target.Position.X - edge.X, 0, target.Position.Z - edge.Z).Magnitude
	if not edge or not flatGap or flatGap > G.Reach then
		return false
	end
	local spot = Vector3.new((edge :: Vector3).X, home.Y, (edge :: Vector3).Z)
	grabbing[crew] = true
	npc:SetAttribute("Busy", true)
	task.spawn(function()
		local ghost: BasePart? = nil
		local ok, err = pcall(function()
			CampService.Pose(npc, "Walk")
			walk(npc, spot)
			local here = npc:GetPivot().Position
			-- it drifted out of reach, someone hooked it, or the gull got it: give up and walk back
			if not target.Parent or target:GetAttribute("HookedBy") ~= nil
				or Vector3.new(target.Position.X - here.X, 0, target.Position.Z - here.Z).Magnitude > G.Reach then
				return
			end
			npc:PivotTo(CFrame.lookAt(here, Vector3.new(target.Position.X, here.Y, target.Position.Z)))
			CampService.Pose(npc, "Throw") -- cast the net
			task.wait(0.4)
			if not target.Parent or target:GetAttribute("HookedBy") ~= nil or not npc.Parent or not raft.Parent then
				return -- (helper or raft gone: leave it in the sea rather than take it for nobody)
			end
			-- A look-alike flies in on the line; the real one leaves the sea now (DebrisService decides it's free).
			local look = target:Clone() -- (nil if not Archivable: then it just pops on the deck)
			local item, amount = DebrisService.Take(target)
			if not item or amount <= 0 then
				if look then
					look:Destroy()
				end
				return
			end
			local feet = here - npc:GetPivot().LookVector * 2 - Vector3.new(0, 2, 0) -- behind them (in front is the water)
			if look then
				ghost = look
				for _, d in look:GetDescendants() do
					if not (d:IsA("SpecialMesh") or d:IsA("Decal") or d:IsA("Texture") or d:IsA("SurfaceAppearance")) then
						d:Destroy()
					end
				end
				for name in look:GetAttributes() do
					look:SetAttribute(name, nil)
				end
				for _, tag in look:GetTags() do
					look:RemoveTag(tag)
				end
				look.Name = "NetPull"
				look.Anchored, look.CanQuery, look.CanCollide, look.CanTouch = true, false, false, false
				look.Parent = workspace
				netLine(npc, look)
				local from = look.Position
				local t0 = os.clock()
				while look.Parent and npc.Parent do
					local a = math.min(1, (os.clock() - t0) / G.PullSeconds)
					look.Position = from:Lerp(feet, a) + Vector3.new(0, math.sin(a * math.pi) * 6, 0) -- up out of the water and over their head
					if a >= 1 then
						break
					end
					task.wait()
				end
				look:Destroy()
				ghost = nil
			end
			if not raft.Parent then
				return
			end
			local CarryService = require(script.Parent:WaitForChild("CarryService")) :: any
			local thing = CarryService.Spawn(raft, item, amount, feet)
			thing:SetAttribute("GrabbedBy", npc:GetAttribute("HelperName"))
			grabPops += 1
			local at = thing.Position
			crew:SetAttribute("GrabPop", `{item}|{math.floor(at.X * 10) / 10},{math.floor(at.Y * 10) / 10},{math.floor(at.Z * 10) / 10}|{amount}|{grabPops}`)
			CampService.Pose(npc, "Cheer")
			task.wait(1.2)
		end)
		if ghost then
			ghost:Destroy() -- (an error mid-pull must not leave the look-alike floating)
		end
		if not ok then
			warn("HelperJobService grab:", err)
		end
		if npc.Parent then
			CampService.Pose(npc, "Walk")
			walk(npc, home.Position)
			if npc.Parent then
				npc:PivotTo(home)
				CampService.Pose(npc, if crew:GetAttribute("Slacking") == true then "Slack" else "Idle")
			end
			npc:SetAttribute("Busy", nil)
		end
		grabbing[crew] = nil
		if crew.Parent then -- (a crew that left must not stay in the table: the tick only cleans up `idle`)
			lastGrab[crew] = os.clock()
		end
	end)
	return true
end

-- Every tick: a free helper with a grab job, idle last turn, not napping, may go for one floating thing.
local function maybeGrab(crew: Instance, raft: Model, npc: Model, now: number)
	local who = crew:GetAttribute("Crew")
	if not (G and typeof(who) == "string" and G.Jobs[who]) or grabbing[crew] or not idle[crew] then
		return
	end
	if crew:GetAttribute("Slacking") == true or npc:GetAttribute("Busy") == true then
		return
	end
	if now - (lastGrab[crew] or 0) < G.Every or grabsLying(raft, npc) >= G.MaxLying then
		return
	end
	lastGrab[crew] = now -- (also when nothing is near: look again after Every)
	grab(crew, raft, npc)
end

local function tick()
	local folder = workspace:FindFirstChild("Camps")
	if not folder then
		return
	end
	local now = os.clock()
	for _, crew in folder:GetChildren() do
		local job, npc, raft = crewParts(crew)
		if job and npc and raft then
			setUp(crew)
			if crew:GetAttribute("Slacking") == true then
				continue -- napping: no jobs until someone wakes them
			end
			if grabbing[crew] then
				continue -- out at the deck edge pulling something in
			end
			maybeGrab(crew, raft, npc, now)
			if grabbing[crew] then
				continue
			end
			if now - (lastRun[crew :: Model] or 0) >= job.Seconds[level(crew)] then
				lastRun[crew :: Model] = now
				local S = C.Slack
				if S and math.random() < S.Chance and now - (lastWake[crew] or 0) >= S.Rest then
					lastWake[crew] = now -- (also the time they started slacking: no slacking right at server start)
					crew:SetAttribute("Slacking", true)
					CampService.Pose(npc, "Slack")
					local prompt = npc:FindFirstChild("TalkPrompt", true) :: ProximityPrompt?
					if prompt then
						prompt.ActionText = "Wake up!"
					end
					continue
				end
				local helped = work(crew, raft, npc, job)
				idle[crew] = #helped == 0
				if #helped > 0 then
					popFor(crew, npc, job.Icon, job.Sound, job.Pose, helped)
				end
			end
			if now - (lastMax[crew :: Model] or 0) >= 45 then
				lastMax[crew :: Model] = now
				if makeMax(crew, raft, npc, job) then
					local owner = ownerOf(raft)
					popFor(crew, npc, job.Max.Icon, "Hammer", "Hammer", if owner then { owner } else {})
				end
			end
		end
	end
	for crew in lastRun do
		if not crew.Parent then
			lastRun[crew] = nil
			lastMax[crew] = nil
			lastWake[crew] = nil
		end
	end
	for crew in idle do
		if not crew.Parent then
			idle[crew] = nil
			lastGrab[crew] = nil
		end
	end
end

-- May this player work with this helper? (in the raft owner's crew, alive, close)
local function mayUse(player: Player, crew: Instance): (any, Model?, Model?)
	local job, npc, raft = crewParts(crew)
	if not (job and npc and raft) then
		return nil, nil, nil
	end
	local owner = ownerOf(raft)
	local root = rootOf(player)
	if not owner or not root or not table.find(CrewService.GetMembers(owner), player) then
		return nil, nil, nil
	end
	if (root.Position - npc:GetPivot().Position).Magnitude > 22 then
		return nil, nil, nil
	end
	return job, npc, raft
end

local function onRequest(player: Player, action: any, crew: any)
	local now = os.clock()
	if now - (lastAsk[player] or 0) < 0.3 then
		return
	end
	lastAsk[player] = now
	if typeof(crew) ~= "Instance" or crew.Parent ~= workspace:FindFirstChild("Camps") then
		return
	end
	local job, npc = mayUse(player, crew)
	if not job or not npc then
		helperEvent:FireClient(player, "Result", false, "Get closer")
		return
	end
	setUp(crew)
	local lv = level(crew)
	if action == "Give" then
		local room = C.Box[lv] - box(crew)
		if room <= 0 then
			helperEvent:FireClient(player, "Result", false, "Box full")
			return
		end
		local got = take(player, job.Needs, room)
		if got <= 0 then
			helperEvent:FireClient(player, "Result", false, "You have none")
			return
		end
		crew:SetAttribute("Box", box(crew) + got)
		helperEvent:FireClient(player, "Result", true, `+{got}`)
		popFor(crew, npc, job.Icon, "Pickup", "Wave", { player })
	elseif action == "Upgrade" then
		local cost = job.Upgrade[lv]
		if not cost then
			helperEvent:FireClient(player, "Result", false, "Max level")
			return
		end
		if InventoryService.Get(player, "Coins") < cost.Coins or have(player, job.Needs) < cost.Need then
			helperEvent:FireClient(player, "Result", false, "Not enough")
			return
		end
		InventoryService.Remove(player, "Coins", cost.Coins)
		take(player, job.Needs, cost.Need)
		crew:SetAttribute("Level", lv + 1)
		crew:SetAttribute("BoxMax", C.Box[lv + 1])
		helperEvent:FireClient(player, "Result", true, "Level up!")
		popFor(crew, npc, "⭐", "Pickup", "Cheer", { player })
	end
end

function HelperJobService.Init()
	local remotes = ReplicatedStorage:FindFirstChild("Remotes")
	if not remotes then
		remotes = Instance.new("Folder")
		remotes.Name = "Remotes"
		remotes.Parent = ReplicatedStorage
	end
	helperEvent = Instance.new("RemoteEvent")
	helperEvent.Name = "Helper"
	helperEvent.Parent = remotes
	helperEvent.OnServerEvent:Connect(onRequest)
	Players.PlayerRemoving:Connect(function(p)
		lastAsk[p] = nil
	end)
	-- The helper's prompt (CampService) opens their card for crew members.
	CampService.SetOnHelper(function(player: Player, crew: Model)
		local _, npc = mayUse(player, crew)
		if not npc then
			return
		end
		if crew:GetAttribute("Slacking") == true then
			-- Back to work! They jump up and get a job done straight away.
			crew:SetAttribute("Slacking", nil)
			lastWake[crew] = os.clock()
			lastRun[crew] = 0
			local prompt = npc:FindFirstChild("TalkPrompt", true) :: ProximityPrompt?
			if prompt then
				prompt.ActionText = "Upgrade"
			end
			popFor(crew, npc, "💪", "Alert", "WakeUp", { player })
			helperEvent:FireClient(player, "Woke", crew)
			return
		end
		setUp(crew)
		helperEvent:FireClient(player, "Open", crew)
	end)
end

function HelperJobService.Start()
	if not (C and C.Enabled) then
		return
	end
	task.spawn(function()
		while true do
			task.wait(1)
			local ok, err = pcall(tick)
			if not ok then
				warn("HelperJobService:", err)
			end
		end
	end)
end

return HelperJobService
