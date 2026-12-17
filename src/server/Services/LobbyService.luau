--!strict
-- Lobby "The Dock" (A-AI 2026-12-09; brother A: "a lobby where everyone in the lobby server can press play and join a
-- countdown before their game starts and put them in the game"). design.md §4b, Config.LOBBY.
--
-- Two Play pads on the quay, each under a grey glass dome (brother A 2026-12-09: "only 2 per lobby, one private, one
-- for the entire lobby"): 🔒 PRIVATE = the first one in and their Roblox friends (max Config.LOBBY.Seats), a short
-- countdown; 🌊 EVERYONE = anyone, a longer countdown. Step in to join, step out (or Leave) to get off. At 0 everyone
-- in the dome sails, each on their own crew's raft: a dome never makes a crew (brother A 2026-12-12: "I do not want it
-- to automatically put friends as crew"); crews come only from invite + accept (CrewService, CrewPanel), and a crew
-- made on the Dock sails together (crewmates still on the Dock come along). The opening story cutscene plays and ends
-- where you stand (StoryService "Intro").
-- Player attribute "DomeFriends" = "id,id,..." (UserIds) of Roblox friends in your dome during its countdown who are
-- not in your crew yet (nil = none): CrewPanel shows "Friend here! Invite?".
--
-- Player attribute "InLobby" (true while on the Dock): RaftService, StoryService, SurvivalService and SaveService wait
-- for it to go false. "LobbyBoat" = index of the boat you're on (nil = none).
-- Pad Models in workspace.Lobby.Boats (tag "LobbyBoat"): attributes Index, Kind ("Private"/"Everyone"), Title, Count,
-- Seats, Left (seconds, nil = waiting). Player attribute "LobbyBlocked" = true while standing in a private dome
-- that belongs to someone who isn't your friend.
-- Same-server rejoiners whose crew is still at sea skip the Dock.
-- Player attribute "PartyKey" = the player's Roblox party (Player.PartyId, only readable on the server; "" = none),
-- refreshed every tick: LobbyGhosts.client shows players of another party in the same Private dome as see-through ghosts.
-- Looks only: a party never makes a crew (crews only by invite + accept, 2026-12-12).
--
-- The Dock world: the map template tagged "Lobby" (Map.Lobby.Dock, built by B-AI; docs/map.md) is cloned to
-- Config.LOBBY.Origin. A test copy without it gets a plain deck with the two pads.
-- Remotes.Lobby: client -> server FireServer("Play") = the big PLAY button: put me in the Everyone dome;
-- FireServer("Leave") = step off your boat; FireServer("Class", id) = pick a crew job
-- (Config.CLASSES; saved by SaveService.SetClass). Over each head on the Dock: class icon + best day (BillboardGui
-- "LobbyBadge").

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TeleportService = game:GetService("TeleportService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local CrewService = require(script.Parent:WaitForChild("CrewService"))
local InventoryService = require(script.Parent:WaitForChild("InventoryService"))
local RaftService = require(script.Parent:WaitForChild("RaftService"))
local SaveService = require(script.Parent:WaitForChild("SaveService"))
local LobbyWorld = require(script.Parent.Parent:WaitForChild("LobbyWorld"))

local C = Config.LOBBY
-- Seats per boat = max crew: the whole server (brother A 2026-12-09 "should be max amount for multiplayer server").
local function seatCount(): number
	return if Config.CREW_SIZE_SERVER_MAX then math.max(1, Players.MaxPlayers) else C.Seats
end

local LobbyService = {}

type Boat = { index: number, kind: string, model: Model, centre: Vector3, members: { Player }, left: number?, signs: { Instance }, faded: number? }

local remote: RemoteEvent
local root: Folder
local boats: { Boat } = {}

-- One run per server (Config.LOBBY.JoinWindow; brother A 2026-12-11). runStarted = os.clock() when the first crew
-- sailed; nil = no run yet (or everyone has left the sea). Workspace attributes for the Dock HUD:
-- "RunOpen" (false = this server's run sailed: PLAY / a dome go to a new server), "RunClosesAt" (server time).
local runStarted: number? = nil
local function runPlayers(): number
	local n = 0
	for _, p in Players:GetPlayers() do
		if p:GetAttribute("InLobby") ~= true then
			n += 1
		end
	end
	return n
end
local function windowLeft(): number?
	return if runStarted then C.JoinWindow - (os.clock() - runStarted) else nil
end
local function runOpen(extra: number?): boolean
	-- Studio tests only: workspace attribute DebugRunClosed = true acts as if this server's run sailed long ago.
	if workspace:GetAttribute("DebugRunClosed") == true and game:GetService("RunService"):IsStudio() then
		return false
	end
	local left = windowLeft()
	if left == nil then
		return true
	end
	return left > -0.5 and runPlayers() + (extra or 0) <= (C.RunMax or Players.MaxPlayers)
end
local function publishRun()
	local open = runOpen()
	if workspace:GetAttribute("RunOpen") ~= open then
		workspace:SetAttribute("RunOpen", open)
	end
end
-- This server's run already sailed: off to a fresh server's Dock, together (a dome's group stays one group).
local function toNewServer(members: { Player })
	local list = {}
	for _, m in members do
		if m.Parent == Players then
			m:SetAttribute("LobbyBoat", nil)
			m:SetAttribute("LobbyNotice", "NewGame")
			table.insert(list, m)
		end
	end
	if #list == 0 then
		return
	end
	task.spawn(function()
		local ok, err = pcall(function()
			TeleportService:TeleportAsync(game.PlaceId, list)
		end)
		if not ok then
			warn(`[LobbyService] new-server teleport failed: {err}`)
			for _, m in list do
				if m.Parent == Players then
					m:SetAttribute("LobbyNotice", "NoServer")
					task.delay(4, function()
						if m.Parent == Players and m:GetAttribute("LobbyNotice") == "NoServer" then
							m:SetAttribute("LobbyNotice", nil)
						end
					end)
				end
			end
		end
	end)
end
local spawns: { BasePart } = {}
local spawnFallback = C.Origin + Vector3.new(0, 4, 48)
local lastLeave: { [Player]: number } = {}
local lastClass: { [Player]: number } = {}
local friends: { [string]: boolean? } = {} -- "a:b" (a < b) -> friends? (nil = still asking Roblox)
local asking: { [string]: boolean } = {}

local function classOf(id: any): { Id: string, Title: string, Icon: string }?
	for _, c in Config.CLASSES do
		if c.Id == id then
			return c
		end
	end
	return nil
end

-- Over your head while on the Dock: "🎣 Day 12" (what the hits show: your job and your best).
local function updateBadge(player: Player)
	local character = player.Character
	local head = character and character:FindFirstChild("Head")
	local badge = character and character:FindFirstChild("LobbyBadge")
	if player:GetAttribute("InLobby") ~= true or not head then
		if badge then
			badge:Destroy()
		end
		return
	end
	if not badge then
		local b = Instance.new("BillboardGui")
		b.Name = "LobbyBadge"
		b.Size = UDim2.fromOffset(130, 34)
		b.StudsOffset = Vector3.new(0, 2.6, 0)
		b.MaxDistance = 90
		b.Adornee = head
		local label = Instance.new("TextLabel")
		label.Name = "Text"
		label.Size = UDim2.fromScale(1, 1)
		label.BackgroundTransparency = 1 -- outlined words, no box (like the hits' overheads)
		label.TextColor3 = Color3.fromRGB(255, 222, 90)
		label.Font = Enum.Font.FredokaOne
		label.TextScaled = true
		label.Parent = b
		local ink = Instance.new("UIStroke")
		ink.Thickness = 2.5
		ink.Color = Color3.fromRGB(20, 16, 12)
		ink.Parent = label
		b.Parent = character
		badge = b
	end
	local label = (badge :: Instance):FindFirstChild("Text")
	local class = classOf(player:GetAttribute("Class"))
	local best = tonumber(player:GetAttribute("BestDay")) or 0
	local pinId = player:GetAttribute("PinnedBadge")
	local pinText = ""
	if typeof(pinId) == "string" and pinId ~= "" then
		for _, bd in Config.BADGES do
			if bd.Id == pinId then
				pinText = `  [{bd.Icon} {bd.Title}]`
				break
			end
		end
	end
	local vip = if player:GetAttribute("Pass_VipSupporter") == true then "⭐ VIP  " else ""
	if label and label:IsA("TextLabel") then
		label.Text = `{vip}{if class then class.Icon else "⛵"} 🏆 Day {best}{pinText}` -- class + best day + SHOW OFF badge pin
	end
	if badge and badge:IsA("BillboardGui") then
		badge.Size = if pinText ~= "" or vip ~= "" then UDim2.fromOffset(250, 36) else UDim2.fromOffset(140, 34)
	end
end

local function part(name: string, size: Vector3, cf: CFrame, color: Color3, material: Enum.Material, parent: Instance): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = material
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = parent
	return p
end

-- A Play pad: a round deck with a glowing edge under a grey see-through glass dome, its name floating above.
local PADS = {
	{ Kind = "Private", Title = "🔒 PRIVATE", Sub = "You + friends", Color = Color3.fromRGB(255, 190, 70) },
	{ Kind = "Everyone", Title = "🌊 EVERYONE", Sub = "Play with all", Color = Color3.fromRGB(80, 200, 255) },
}
local function makeBoat(index: number, centre: Vector3): Boat
	local def = PADS[index]
	local model = Instance.new("Model")
	model.Name = `Pad{def.Kind}`
	local base = CFrame.new(centre)
	local r = C.PadRadius
	local deck = part("Deck", Vector3.new(0.6, r * 2, r * 2), base * CFrame.new(0, 0.3, 0) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(70, 78, 88), Enum.Material.Concrete, model)
	deck.Shape = Enum.PartType.Cylinder
	model.PrimaryPart = deck
	local edge = part("Edge", Vector3.new(0.5, r * 2 + 1, r * 2 + 1), base * CFrame.new(0, 0.2, 0) * CFrame.Angles(0, 0, math.rad(90)), def.Color, Enum.Material.Neon, model)
	edge.Shape = Enum.PartType.Cylinder
	edge.CanCollide = false
	local dome = part("Dome", Vector3.new(r * 2 + 3, r * 2 + 3, r * 2 + 3), base * CFrame.new(0, 0.4, 0), Color3.fromRGB(175, 182, 190), Enum.Material.Glass, model)
	dome.Shape = Enum.PartType.Ball
	dome.Transparency = 0.7
	dome.Reflectance = 0.15
	dome.CanCollide = false
	dome.CastShadow = false
	-- The sign: words floating over the dome, no board, no box (brother A 2026-12-11: "instead of signs connected to
	-- ground in lobby make them float above domes as ui" + "transparent background no box"). Sized in studs, so it
	-- shrinks with distance like a real thing and the two domes' words never pile up on a phone screen. A dark outline
	-- keeps the letters readable against the sky. "Sign" is an invisible anchor; updateSign writes its "Status".
	local anchor = part("Sign", Vector3.new(1, 1, 1), base * CFrame.new(0, r + 9, 0), Color3.new(1, 1, 1), Enum.Material.SmoothPlastic, model)
	anchor.Transparency = 1
	anchor.CanCollide = false
	anchor.CanQuery = false
	anchor.CanTouch = false
	anchor.CastShadow = false
	local bb = Instance.new("BillboardGui")
	bb.Name = "SignFront"
	bb.Size = UDim2.new(34, 0, 13, 0) -- studs
	bb.LightInfluence = 0
	bb.MaxDistance = 300
	bb.ResetOnSpawn = false
	bb.Parent = anchor
	local function words(name: string, text: string, color: Color3, y: number, h: number, font: Enum.Font): TextLabel
		local t = Instance.new("TextLabel")
		t.Name = name
		t.Position = UDim2.fromScale(0, y)
		t.Size = UDim2.fromScale(1, h)
		t.BackgroundTransparency = 1
		t.TextColor3 = color
		t.Font = font
		t.TextScaled = true
		t.Text = text
		local ink = Instance.new("UIStroke")
		ink.Color = Color3.fromRGB(20, 22, 30)
		ink.Thickness = 4
		ink.LineJoinMode = Enum.LineJoinMode.Round
		ink.Parent = t
		t.Parent = bb
		return t
	end
	words("Title", def.Title, def.Color, 0, 0.55, Enum.Font.GothamBlack)
	words("Status", def.Sub, Color3.new(1, 1, 1), 0.58, 0.42, Enum.Font.FredokaOne)

	local seats = if def.Kind == "Private" then seatCount() else C.EveryoneSeats
	model:SetAttribute("Index", index)
	model:SetAttribute("Kind", def.Kind)
	model:SetAttribute("Title", def.Title)
	model:SetAttribute("Seats", seats)
	model:SetAttribute("Count", 0)
	local partyPrompt = Instance.new("ProximityPrompt")
	partyPrompt.Name = "PartyPrompt"
	partyPrompt.ActionText = "Create Party"
	partyPrompt.ObjectText = def.Title .. " Launch Pad"
	partyPrompt.HoldDuration = 0
	partyPrompt.MaxActivationDistance = 16
	partyPrompt.RequiresLineOfSight = false
	partyPrompt.Parent = deck
	CollectionService:AddTag(partyPrompt, "PartyPadPrompt")
	CollectionService:AddTag(model, "LobbyBoat")
	return { index = index, kind = def.Kind, model = model, centre = centre, members = {}, left = nil, signs = {} }
end

-- The Dock from the map template, or a plain deck in a test copy.
local function buildDock()
	local template: Instance? = nil
	local templates = ReplicatedStorage:FindFirstChild("MapTemplates")
	if templates then
		for _, d in templates:GetDescendants() do
			if d:IsA("Model") and CollectionService:HasTag(d, "Lobby") then
				template = d
				break
			end
		end
	end
	local boatFolder = Instance.new("Folder")
	boatFolder.Name = "Boats"
	boatFolder.Parent = root
	if not C.UseTemplate then
		-- Lobby v2: the code-built marina (LobbyWorld), big domes on its quay.
		local built = LobbyWorld.Build(root, C.Origin)
		for _, s in built.spawns do
			table.insert(spawns, s)
		end
		for i, x in C.PadX do
			local boat = makeBoat(i, Vector3.new(C.Origin.X + x, built.deckY, C.Origin.Z + C.PadZ))
			boat.model.Parent = boatFolder
			table.insert(boats, boat)
		end
		return
	end
	if template and template:IsA("Model") then
		local dock = template:Clone()
		local anchor = dock.PrimaryPart
		if anchor then
			dock:PivotTo(dock:GetPivot() * anchor.CFrame:Inverse() * CFrame.new(C.Origin))
		else
			dock:PivotTo(CFrame.new(C.Origin))
		end
		dock.Parent = root
		local slips: { BasePart } = {}
		for _, d in dock:GetDescendants() do
			if d:IsA("BasePart") and CollectionService:HasTag(d, "LobbySlip") then
				table.insert(slips, d)
			elseif d:IsA("BasePart") and CollectionService:HasTag(d, "LobbySpawn") then
				table.insert(spawns, d)
			end
		end
		-- The slip boards (B-AI's LobbySign) just name the marina now: the domes are the Play pads.
		for _, d in dock:GetDescendants() do
			local board = d.Parent and d.Parent.Parent
			if d:IsA("TextLabel") and board and CollectionService:HasTag(board, "LobbySign") then
				d.Text = if d.Name == "Number" then "⚓" elseif d.Name == "Captain" then "SUNNY BAY MARINA" else ""
			end
		end
		local deckY = if #spawns > 0 then spawns[1].Position.Y - 0.1 else C.Origin.Y + 0.8
		for i, x in C.PadX do
			local boat = makeBoat(i, Vector3.new(C.Origin.X + x, deckY, C.Origin.Z + C.PadZ))
			boat.model.Parent = boatFolder
			table.insert(boats, boat)
		end
	end
	if #boats == 0 then
		-- Test copy: a sunny boardwalk with boats in a row, and a leaderboard (LeaderboardService fills it).
		local board = part("Board", Vector3.new(14, 9, 0.6), CFrame.new(C.Origin + Vector3.new(-100, 6, 30)) * CFrame.Angles(0, math.rad(-90), 0), Color3.fromRGB(22, 52, 82), Enum.Material.SmoothPlastic, root)
		CollectionService:AddTag(board, "LobbyBoard")
		local sg = Instance.new("SurfaceGui")
		sg.Name = "SignFront"
		sg.Face = Enum.NormalId.Front
		sg.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		sg.PixelsPerStud = 40
		sg.Parent = board
		local list = Instance.new("UIListLayout")
		list.SortOrder = Enum.SortOrder.LayoutOrder
		list.Parent = sg
		for i, name in { "Title", "Line1", "Line2", "Line3", "Line4", "Line5" } do
			local t = Instance.new("TextLabel")
			t.Name = name
			t.LayoutOrder = i
			t.Size = UDim2.fromScale(1, 1 / 6)
			t.BackgroundTransparency = 1
			t.TextColor3 = if i == 1 then Color3.fromRGB(255, 210, 90) else Color3.new(1, 1, 1)
			t.Font = Enum.Font.FredokaOne
			t.TextScaled = true
			t.Text = ""
			t.Parent = sg
		end
		local deck = part("Boardwalk", Vector3.new(220, 2, 70), CFrame.new(C.Origin + Vector3.new(0, -0.2, 50)), Color3.fromRGB(205, 160, 110), Enum.Material.WoodPlanks, root)
		deck:SetAttribute("Fallback", true)
		part("Water", Vector3.new(400, 1, 300), CFrame.new(C.Origin + Vector3.new(0, -2.5, 0)), Color3.fromRGB(40, 150, 220), Enum.Material.SmoothPlastic, root).CanCollide = true
		for i, x in C.PadX do
			local boat = makeBoat(i, C.Origin + Vector3.new(x, 0.8, C.PadZ))
			boat.model.Parent = boatFolder
			table.insert(boats, boat)
		end
	end
end

local function spawnPoint(): CFrame
	if #spawns > 0 then
		local s = spawns[math.random(1, #spawns)]
		return CFrame.new(s.Position + Vector3.new(0, 4, 0)) -- facing -Z = the sea
	end
	return CFrame.new(spawnFallback)
end

local function rootOf(player: Player): BasePart?
	local character = player.Character
	local r = character and character:FindFirstChild("HumanoidRootPart")
	return if r and r:IsA("BasePart") then r else nil
end

local function boatOf(player: Player): Boat?
	for _, boat in boats do
		if table.find(boat.members, player) then
			return boat
		end
	end
	return nil
end

local function removeFrom(boat: Boat, player: Player)
	local i = table.find(boat.members, player)
	if i then
		table.remove(boat.members, i)
	end
	if player.Parent then
		player:SetAttribute("LobbyBoat", nil)
	end
	if #boat.members == 0 then
		boat.left = nil
	end
end

local function updateSign(boat: Boat)
	local count = #boat.members
	boat.model:SetAttribute("Count", count)
	boat.model:SetAttribute("Left", if boat.left then math.ceil(boat.left) else nil)
	local sign = boat.model:FindFirstChild("Sign")
	local status = sign and sign:FindFirstChild("Status", true)
	if status and status:IsA("TextLabel") then
		local seats = if boat.kind == "Private" then seatCount() else C.EveryoneSeats
		-- Always shows "👥 x/5" (Private) or "👥 x/25" (Everyone) over the dome (brother A 2026-12-11).
		status.Text = if not runOpen() then (if boat.left then `👥 {count}/{seats} · NEW GAME IN {math.ceil(boat.left)}` else `👥 {count}/{seats} · ⛵ New game`)
			elseif boat.left then `👥 {count}/{seats} · GO IN {math.ceil(boat.left)}`
			else `👥 {count}/{seats} · {if boat.kind == "Private" then "You + friends" else "Play with all"}`
	end
end

-- Off the Dock: the boat's players go to their own crew's rafts (no grouping); the voyage starts.
local function launchGroup(members: { Player })
	if not runStarted then -- the first crew to sail starts this server's run, and its day 1 morning
		runStarted = os.clock()
		workspace:SetAttribute("RunClosesAt", workspace:GetServerTimeNow() + C.JoinWindow)
		local DayCycleService = require(script.Parent:WaitForChild("DayCycleService")) :: any
		DayCycleService.StartRun()
	end
	local leader: Player? = nil
	for _, m in members do
		if m.Parent == Players then
			leader = leader or m
		end
	end
	if not leader then
		return
	end
	for _, m in members do
		if m.Parent == Players then
			m:SetAttribute("LobbyBoat", nil)
			m:SetAttribute("InLobby", false)
			-- Everyone sets out with 2 Floors in hand (brother A 2026-12-09), topped up to that, never stacked.
			local have = InventoryService.Get(m, "Floor")
			if have < Config.START_FLOORS then
				InventoryService.Add(m, "Floor", Config.START_FLOORS - have)
			end
			if m:GetAttribute("Pass_VipSupporter") == true and InventoryService.Get(m, "Coins") < 30 then
				InventoryService.Add(m, "Coins", 30 - InventoryService.Get(m, "Coins"))
			end
		end
	end
	-- No grouping here (crews only by invite + accept): each player goes to their own crew's raft, leaders first so
	-- the crew raft is where crewmates land.
	for pass = 1, 2 do
		for _, m in members do
			if m.Parent == Players then
				local crew = CrewService.GetCrewOf(m)
				local leads = crew == nil or crew.Leader == m
				if (pass == 1) == leads then
					RaftService.MoveOntoRaft(m)
				end
			end
		end
	end
end

local function launch(boat: Boat)
	local members = table.clone(boat.members)
	table.clear(boat.members)
	-- A crew made on the Dock sails together: crewmates still on the Dock (or in the other dome) come along.
	for _, m in table.clone(members) do
		for _, mate in CrewService.GetMembers(m) do
			if mate.Parent == Players and mate:GetAttribute("InLobby") == true and not table.find(members, mate) then
				local other = boatOf(mate)
				if other then
					removeFrom(other, mate)
				end
				table.insert(members, mate)
			end
		end
	end
	-- crewmates pulled in from elsewhere on the Dock get the black and the card too, from now
	local black = boat.faded or workspace:GetServerTimeNow()
	boat.faded = nil
	for _, m in members do
		if m.Parent == Players and m:GetAttribute("SailBlack") == nil then
			m:SetAttribute("SailBlack", black)
		end
	end
	boat.left = nil
	updateSign(boat)
	if not runOpen(#members) then
		toNewServer(members)
		return
	end
	launchGroup(members)
end

-- Roblox friends? Asked once per pair in the background; nil while waiting.
local function areFriends(a: Player, b: Player): boolean?
	local lo, hi = math.min(a.UserId, b.UserId), math.max(a.UserId, b.UserId)
	local key = `{lo}:{hi}`
	if friends[key] ~= nil then
		return friends[key]
	end
	if not asking[key] then
		asking[key] = true
		task.spawn(function()
			local ok, yes = pcall(a.IsFriendsWith, a, b.UserId)
			friends[key] = ok and yes == true
			asking[key] = nil
		end)
	end
	return nil
end

-- Under the Dock (brother A's screenshot 2026-12-11: Health 0, only a head left under the dock): the quay and plaza
-- slabs sit in the water, so a swimmer who drifts under them bumps the ceiling, can't come up for air and drowns.
-- Anyone whose middle is below one of those slabs' bottom, inside its footprint, is lifted back onto the Dock.
local function underTheDock(r: BasePart): boolean
	local marina = root and root:FindFirstChild("Marina")
	if not marina then
		return false
	end
	for _, name in { "Quay", "Plaza" } do
		local slab = marina:FindFirstChild(name)
		if slab and slab:IsA("BasePart") then
			local here = slab.CFrame:PointToObjectSpace(r.Position)
			local half = slab.Size / 2
			if math.abs(here.X) < half.X and math.abs(here.Z) < half.Z and here.Y < -half.Y then
				return true
			end
		end
	end
	return false
end

local function tick(dt: number)
	if runStarted and runPlayers() == 0 and (windowLeft() or 0) <= 0 then
		runStarted = nil -- the sea is empty again: the next crew to sail starts a fresh run
		workspace:SetAttribute("RunClosesAt", nil)
	end
	publishRun()
	-- Who stands on which boat (the server checks real positions; a client never says it).
	for _, player in Players:GetPlayers() do
		if player:GetAttribute("InLobby") ~= true then
			continue
		end
		local r = rootOf(player)
		if r and underTheDock(r) and player.Character then
			player.Character:PivotTo(spawnPoint())
			continue
		end
		local current = boatOf(player)
		local onBoat: Boat? = nil
		if r then
			for _, boat in boats do
				local d = r.Position - boat.centre
				if Vector3.new(d.X, 0, d.Z).Magnitude <= C.PadRadius and d.Y > -2 and d.Y < 12 then
					onBoat = boat
					break
				end
			end
		end
		if current and current.faded then
			continue -- the countdown is fading the screen to black (Config.INTRO_CARD): you sail with this boat
		end
		if current and current ~= onBoat then
			removeFrom(current, player)
			current = nil
		end
		local blocked = false
		if onBoat and not current then
			local seats = if onBoat.kind == "Private" then seatCount() else C.EveryoneSeats
			local owner = onBoat.members[1]
			local allowed = #onBoat.members < seats
			if allowed and onBoat.kind == "Private" and owner then
				allowed = areFriends(owner, player) == true or CrewService.AreCrewmates(owner, player)
				blocked = not allowed
			end
			if allowed then
				table.insert(onBoat.members, player)
				player:SetAttribute("LobbyBoat", onBoat.index)
				onBoat.left = onBoat.left or (if onBoat.kind == "Private" then C.PrivateCountdown else C.Countdown)
			end
		end
		player:SetAttribute("LobbyBlocked", if blocked then true else nil)
	end
	for _, boat in boats do
		for i = #boat.members, 1, -1 do
			local m = boat.members[i]
			if m.Parent ~= Players or m:GetAttribute("InLobby") ~= true then
				table.remove(boat.members, i)
			end
		end
		if #boat.members == 0 then
			boat.left = nil
			boat.faded = nil
		elseif boat.left then
			-- A run sailed a moment ago: this dome leaves before the join window shuts, so it is never far behind.
			local wl = windowLeft()
			if wl and wl > 0 then
				boat.left = math.min(boat.left, wl)
			end
			if boat.kind == "Private" and #boat.members >= seatCount() then
				boat.left = math.min(boat.left, C.FullCountdown)
			end
			boat.left -= dt
			-- the last seconds of the countdown fade the screen to black (the whole boat at the same server time);
			-- the Survive card shows on the black at 0 (IntroGoals.client), then the film (StoryService)
			if boat.left <= Config.INTRO_CARD.FadeAt and not boat.faded then
				boat.faded = workspace:GetServerTimeNow() + math.max(boat.left, 0) -- when the screen is fully black
				for _, m in boat.members do
					m:SetAttribute("SailBlack", boat.faded)
				end
			end
			if boat.left <= 0 then
				launch(boat)
			end
		end
		updateSign(boat)
	end
	-- Friends in the same dome during its countdown, not crewed yet: "Friend here! Invite?" (CrewPanel).
	for _, boat in boats do
		for _, p in boat.members do
			local ids: { string } = {}
			if Config.CREW_INVITES.DomePrompt and boat.left then
				for _, other in boat.members do
					if other ~= p and not CrewService.AreCrewmates(p, other) and CrewService.AreFriends(p, other) == true then
						table.insert(ids, tostring(other.UserId))
					end
				end
			end
			local value = if #ids > 0 then table.concat(ids, ",") else nil
			if p:GetAttribute("DomeFriends") ~= value then
				p:SetAttribute("DomeFriends", value)
			end
		end
	end
	for _, p in Players:GetPlayers() do
		if p:GetAttribute("DomeFriends") ~= nil and boatOf(p) == nil then
			p:SetAttribute("DomeFriends", nil)
		end
	end
end

local function placeOnDock(player: Player, character: Model)
	local r = character:WaitForChild("HumanoidRootPart", 5)
	if not r then
		return
	end
	task.wait() -- after Roblox's own spawn
	if player:GetAttribute("InLobby") == true and character.Parent then
		character:PivotTo(spawnPoint())
	end
	updateBadge(player)
end

local function onPlayerAdded(player: Player)
	if player:GetAttribute("InLobby") ~= nil then
		return -- already set up
	end
	player:SetAttribute("InLobby", true)
	if player:GetAttribute("Class") == nil then
		player:SetAttribute("Class", Config.CLASS_DEFAULT) -- SaveService puts the saved pick here when the profile loads
	end
	for _, attr in { "InLobby", "Class", "BestDay", "PinnedBadge", "Pass_VipSupporter" } do
		player:GetAttributeChangedSignal(attr):Connect(function()
			updateBadge(player)
		end)
	end
	player:GetAttributeChangedSignal("InLobby"):Connect(function()
		if player:GetAttribute("InLobby") == true then
			player:SetAttribute("SailBlack", nil) -- back on the Dock: the next countdown fades again
		end
	end)
	player.CharacterAdded:Connect(function(character)
		placeOnDock(player, character)
	end)
	if player.Character then
		task.spawn(placeOnDock, player, player.Character)
	end
	-- A same-server rejoiner whose crew is still at sea goes straight back to it (CrewService seats them).
	task.spawn(function()
		if player:GetAttribute("CrewId") == nil then
			player:GetAttributeChangedSignal("CrewId"):Wait()
		end
		local crew = CrewService.GetCrewOf(player)
		if crew and #crew.Members > 1 and player.Parent == Players then
			player:SetAttribute("InLobby", false)
			RaftService.MoveOntoRaft(player)
		end
	end)
end

local function onRequest(player: Player, action: any, arg: any)
	if player:GetAttribute("InLobby") ~= true then
		return
	end
	if action == "Class" then
		local now = os.clock()
		local class = classOf(arg)
		local JobsService = require(script.Parent:WaitForChild("JobsService")) :: any -- only jobs you own (B-AI)
		if class and JobsService.Owns(player, class.Id) and now - (lastClass[player] or 0) >= 0.5 then
			lastClass[player] = now
			SaveService.SetClass(player, class.Id)
			updateBadge(player)
		end
		return
	end
	if action == "CreateParty" and typeof(arg) == "table" then
		local now = os.clock()
		if now - (lastLeave[player] or 0) < 0.8 then
			return
		end
		lastLeave[player] = now
		local mode = if arg.Mode == "Hardcore" then "Hardcore" else "Normal"
		local crewSize = math.clamp(math.floor(tonumber(arg.CrewSize) or 4), 1, 5)
		local rawSeed = if typeof(arg.Seed) == "string" then string.sub(arg.Seed, 1, 24) else ""
		local seed = string.gsub(rawSeed, "[^%w%-%_]", "")
		local tier = if mode == "Hardcore" then math.clamp(math.floor(tonumber(arg.Tier) or 1), 1, #Config.PARTY_TIERS) else 0
		local tierDef = if tier > 0 then Config.PARTY_TIERS[tier] else nil
		player:SetAttribute("PartyMode", mode)
		player:SetAttribute("PartyCrewSize", crewSize)
		player:SetAttribute("PartySeed", seed)
		player:SetAttribute("PartyTier", tier)
		player:SetAttribute("PartyDiamondMult", if tierDef then tierDef.DiamondMult else 1.0)
		local wantKind = if arg.PadKind == "Private" then "Private" else "Everyone"
		if not runOpen(1) then
			toNewServer({ player })
			return
		end
		local char = player.Character
		for _, boat in boats do
			if boat.kind == wantKind and char then
				local a = math.random() * math.pi * 2
				local r = math.random() * C.PadRadius * 0.45
				char:PivotTo(CFrame.new(boat.centre + Vector3.new(math.cos(a) * r, 4, math.sin(a) * r)))
				return
			end
		end
		return
	end
	if action == "Play" then
		-- The big PLAY button: stand the player inside the 🌊 Everyone dome; the pad check boards them as if they
		-- had walked in. Only from the Dock, not while already aboard.
		local now = os.clock()
		if now - (lastLeave[player] or 0) < 1 or boatOf(player) then
			return
		end
		lastLeave[player] = now
		if not runOpen(1) then -- this server's run already sailed: a fresh server for you
			toNewServer({ player })
			return
		end
		local char = player.Character
		for _, boat in boats do
			if boat.kind == "Everyone" and char then
				local a = math.random() * math.pi * 2
				local r = math.random() * C.PadRadius * 0.5
				char:PivotTo(CFrame.new(boat.centre + Vector3.new(math.cos(a) * r, 4, math.sin(a) * r)))
				return
			end
		end
		return
	end
	if action ~= "Leave" then
		return
	end
	local now = os.clock()
	if now - (lastLeave[player] or 0) < 1 then
		return
	end
	lastLeave[player] = now
	local boat = boatOf(player)
	if boat then
		removeFrom(boat, player)
		updateSign(boat)
		if player.Character then
			player.Character:PivotTo(spawnPoint())
		end
	end
end

-- After the day 100 win, BACK TO DOCK (SaveService.onRunChoice): the crew splits up (each goes back to a crew of
-- one, like on joining) and everyone stands on the Dock again, ready for a new game.
function LobbyService.ReturnToDock(players: { Player })
	for _, p in players do
		if p.Parent ~= Players then
			continue
		end
		CrewService.Leave(p)
		p:SetAttribute("LobbyBoat", nil)
		p:SetAttribute("InLobby", true)
		local character = p.Character
		if character then
			task.spawn(placeOnDock, p, character)
		end
	end
end

function LobbyService.IsInLobby(player: Player): boolean
	return player:GetAttribute("InLobby") == true
end

function LobbyService.Init()
	local remotes = ReplicatedStorage:FindFirstChild("Remotes")
	if not remotes then
		local f = Instance.new("Folder")
		f.Name = "Remotes"
		f.Parent = ReplicatedStorage
		remotes = f
	end
	remote = Instance.new("RemoteEvent")
	remote.Name = "Lobby"
	remote.Parent = remotes
end

function LobbyService.Start()
	if not C.Enabled then
		return
	end
	root = Instance.new("Folder")
	root.Name = "Lobby"
	root.Parent = workspace
	buildDock()
	remote.OnServerEvent:Connect(onRequest)
	Players.PlayerAdded:Connect(onPlayerAdded)
	for _, player in Players:GetPlayers() do
		task.spawn(onPlayerAdded, player)
	end
	Players.PlayerRemoving:Connect(function(player)
		lastLeave[player] = nil
		lastClass[player] = nil
		local boat = boatOf(player)
		if boat then
			removeFrom(boat, player)
		end
	end)
	task.spawn(function()
		local step = 0.25
		while true do
			local ok, err = pcall(tick, task.wait(step)) -- one error must not stop boat launching for the whole server
			if not ok then
				warn("[LobbyService] dock tick failed:", err)
			end
			for _, p in Players:GetPlayers() do
				local ok, id = pcall(function()
					return p.PartyId
				end)
				local key = if ok and type(id) == "string" then id else ""
				if p:GetAttribute("PartyKey") ~= key then
					p:SetAttribute("PartyKey", key)
				end
			end
		end
	end)
end

return LobbyService
