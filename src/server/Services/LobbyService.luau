--!strict
-- Lobby "The Dock" (A-AI 2026-12-09; brother A: "a lobby where everyone in the lobby server can press play and join a
-- countdown before their game starts and put them in the game"). design.md §4b, Config.LOBBY.
--
-- Like the hits (99 Nights' boats, DOORS' elevators): you arrive on the Dock. Each raft slip has a boat. Walk onto a
-- boat to join it (up to Config.LOBBY.Seats); the first one aboard starts a countdown (a full boat leaves sooner).
-- At 0 the boat's players become one crew (the first aboard is the captain) and sail out: they go to their raft and
-- the voyage starts (intro, day clock, hunger). Walk off the boat (or press Leave) to get off.
--
-- Player attribute "InLobby" (true while on the Dock): RaftService, StoryService, SurvivalService and SaveService wait
-- for it to go false. "LobbyBoat" = index of the boat you're on (nil = none).
-- Boat Models in workspace.Lobby.Boats: attributes Index, Count, Seats, Left (seconds, nil = waiting).
-- Same-server rejoiners whose crew is still at sea skip the Dock.
--
-- The Dock world: the map template tagged "Lobby" (Map.Lobby.Dock, built by B-AI; docs/map.md) is cloned to
-- Config.LOBBY.Origin. A test copy without it gets a plain deck with Config.LOBBY.FallbackBoats boats.
-- Remotes.Lobby: client -> server FireServer("Leave") = step off your boat; FireServer("Class", id) = pick a crew job
-- (Config.CLASSES; saved by SaveService.SetClass). Over each head on the Dock: class icon + best day (BillboardGui
-- "LobbyBadge").

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local CrewService = require(script.Parent:WaitForChild("CrewService"))
local RaftService = require(script.Parent:WaitForChild("RaftService"))
local SaveService = require(script.Parent:WaitForChild("SaveService"))

local C = Config.LOBBY

local LobbyService = {}

type Boat = { index: number, model: Model, centre: Vector3, members: { Player }, left: number?, signs: { Instance } }

local remote: RemoteEvent
local root: Folder
local boats: { Boat } = {}
local spawns: { BasePart } = {}
local spawnFallback = C.Origin + Vector3.new(0, 4, 48)
local lastLeave: { [Player]: number } = {}
local lastClass: { [Player]: number } = {}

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
		label.BackgroundColor3 = Color3.fromRGB(22, 52, 82)
		label.BackgroundTransparency = 0.25
		label.TextColor3 = Color3.new(1, 1, 1)
		label.Font = Enum.Font.FredokaOne
		label.TextScaled = true
		label.Parent = b
		local corner = Instance.new("UICorner")
		corner.CornerRadius = UDim.new(0.5, 0)
		corner.Parent = label
		b.Parent = character
		badge = b
	end
	local label = (badge :: Instance):FindFirstChild("Text")
	local class = classOf(player:GetAttribute("Class"))
	local best = tonumber(player:GetAttribute("BestDay")) or 0
	if label and label:IsA("TextLabel") then
		label.Text = `{if class then class.Icon else "⛵"} Day {best}`
	end
end

local COLORS = {
	Color3.fromRGB(255, 110, 90), -- coral
	Color3.fromRGB(255, 200, 60), -- sunny yellow
	Color3.fromRGB(90, 210, 160), -- mint
	Color3.fromRGB(70, 170, 235), -- turquoise
	Color3.fromRGB(190, 120, 235),
	Color3.fromRGB(255, 150, 200),
}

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

-- A little rescue boat at a slip: a walkable deck, a painted rim, a flag and a big sign over it.
local function makeBoat(index: number, centre: Vector3): Boat
	local color = COLORS[(index - 1) % #COLORS + 1]
	local model = Instance.new("Model")
	model.Name = `Boat{index}`
	local base = CFrame.new(centre)
	local deck = part("Deck", Vector3.new(16, 1, 22), base * CFrame.new(0, 0.5, 0), Color3.fromRGB(196, 140, 92), Enum.Material.WoodPlanks, model)
	model.PrimaryPart = deck
	for _, side in { -1, 1 } do
		part("Rim", Vector3.new(1.2, 2, 22), base * CFrame.new(side * 8.4, 1, 0), color, Enum.Material.SmoothPlastic, model)
	end
	part("Bow", Vector3.new(16, 2, 1.2), base * CFrame.new(0, 1, -11.4), color, Enum.Material.SmoothPlastic, model)
	-- Gangplank to the quay (+Z is land on the Dock): walk straight aboard from the spawn mats.
	part("Gangplank", Vector3.new(6, 0.6, 13), base * CFrame.new(0, 0.85, 17.5), Color3.fromRGB(150, 105, 70), Enum.Material.WoodPlanks, model)
	part("Hull", Vector3.new(16.6, 2.4, 22.6), base * CFrame.new(0, -1, 0), Color3.fromRGB(245, 245, 240), Enum.Material.SmoothPlastic, model)
	local mast = part("Mast", Vector3.new(0.6, 14, 0.6), base * CFrame.new(-6, 7, -8), Color3.fromRGB(110, 80, 55), Enum.Material.Wood, model)
	part("Flag", Vector3.new(0.2, 3, 5), base * CFrame.new(-6, 12.5, -5.6), color, Enum.Material.Fabric, model)
	-- Glowing ring on the deck: "stand here".
	local ring = part("Ring", Vector3.new(0.2, 13, 13), base * CFrame.new(0, 1.05, 2) * CFrame.Angles(0, 0, math.rad(90)), color, Enum.Material.Neon, model)
	ring.Shape = Enum.PartType.Cylinder
	ring.Transparency = 0.55
	ring.CanCollide = false

	local sign = Instance.new("BillboardGui")
	sign.Name = "Sign"
	sign.Size = UDim2.fromOffset(220, 110)
	sign.StudsOffset = Vector3.new(0, 4, 0)
	sign.AlwaysOnTop = true
	sign.MaxDistance = 220
	sign.Adornee = mast
	sign.Parent = model
	local title = Instance.new("TextLabel")
	title.Name = "Title"
	title.Size = UDim2.new(1, 0, 0.5, 0)
	title.BackgroundColor3 = color
	title.TextColor3 = Color3.new(1, 1, 1)
	title.TextStrokeTransparency = 0.4
	title.Font = Enum.Font.FredokaOne
	title.TextScaled = true
	title.Text = `⛵ BOAT {index}`
	title.Parent = sign
	local tc = Instance.new("UICorner")
	tc.CornerRadius = UDim.new(0, 12)
	tc.Parent = title
	local status = Instance.new("TextLabel")
	status.Name = "Status"
	status.Position = UDim2.fromScale(0, 0.52)
	status.Size = UDim2.new(1, 0, 0.48, 0)
	status.BackgroundTransparency = 1
	status.TextColor3 = Color3.new(1, 1, 1)
	status.TextStrokeTransparency = 0.2
	status.Font = Enum.Font.FredokaOne
	status.TextScaled = true
	status.Text = "Step on to play!"
	status.Parent = sign

	model:SetAttribute("Index", index)
	model:SetAttribute("Seats", C.Seats)
	model:SetAttribute("Count", 0)
	CollectionService:AddTag(model, "LobbyBoat")
	return { index = index, model = model, centre = centre, members = {}, left = nil, signs = {} }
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
		table.sort(slips, function(a, b)
			return (tonumber(a:GetAttribute("Index")) or 0) < (tonumber(b:GetAttribute("Index")) or 0)
		end)
		for i, slip in slips do
			local boat = makeBoat(i, slip.Position)
			-- The Dock's own slip sign boards (B-AI: tag LobbySign, attribute Index, SurfaceGuis SignFront/SignBack
			-- with Number, Captain, BestDay) show the boat; then the floating sign isn't needed.
			local slipIndex = slip:GetAttribute("Index")
			for _, d in dock:GetDescendants() do
				if CollectionService:HasTag(d, "LobbySign") and d:GetAttribute("Index") == slipIndex then
					table.insert(boat.signs, d)
				end
			end
			if #boat.signs > 0 then
				local floating = boat.model:FindFirstChild("Sign")
				if floating then
					floating:Destroy()
				end
			end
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
		local n = C.FallbackBoats
		for i = 1, n do
			local x = (i - (n + 1) / 2) * 36
			local boat = makeBoat(i, C.Origin + Vector3.new(x, 0, 0))
			boat.model.Parent = boatFolder
			table.insert(boats, boat)
		end
	end
end

local function spawnPoint(): CFrame
	if #spawns > 0 then
		local s = spawns[math.random(1, #spawns)]
		return CFrame.new(s.Position + Vector3.new(0, 4, 0)) -- facing -Z = the boats and the sea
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
	local status = sign and sign:FindFirstChild("Status")
	if status and status:IsA("TextLabel") then
		status.Text = if boat.left then `{count}/{C.Seats} · Go in {math.ceil(boat.left)}` else "Step on to play!"
	end
	for _, board in boat.signs do
		for _, label in board:GetDescendants() do
			if not label:IsA("TextLabel") then
				continue
			end
			if label.Name == "Number" then
				label.Text = `⛵ {boat.index}`
			elseif label.Name == "Captain" then
				label.Text = if boat.left then `GO IN {math.ceil(boat.left)}` else "STEP ON TO PLAY"
			elseif label.Name == "BestDay" then
				label.Text = `👤 {count}/{C.Seats}`
			end
		end
	end
end

-- Off the Dock: the boat's players are one crew and go to their raft; the voyage starts.
local function launch(boat: Boat)
	local members = table.clone(boat.members)
	table.clear(boat.members)
	boat.left = nil
	updateSign(boat)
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
		end
	end
	for _, m in members do
		if m.Parent == Players and m ~= leader then
			local ok, why = CrewService.Join(m, leader)
			if not ok then
				warn(`[LobbyService] {m.Name} couldn't join {leader.Name}'s crew: {why}`)
				RaftService.MoveOntoRaft(m)
			end
		end
	end
	RaftService.MoveOntoRaft(leader)
end

local function tick(dt: number)
	-- Who stands on which boat (the server checks real positions; a client never says it).
	for _, player in Players:GetPlayers() do
		if player:GetAttribute("InLobby") ~= true then
			continue
		end
		local r = rootOf(player)
		local current = boatOf(player)
		local onBoat: Boat? = nil
		if r then
			for _, boat in boats do
				local d = r.Position - boat.centre
				if Vector3.new(d.X, 0, d.Z).Magnitude <= C.BoatRadius and d.Y > -4 and d.Y < 14 then
					onBoat = boat
					break
				end
			end
		end
		if current and current ~= onBoat then
			removeFrom(current, player)
			current = nil
		end
		if onBoat and not current and #onBoat.members < C.Seats then
			table.insert(onBoat.members, player)
			player:SetAttribute("LobbyBoat", onBoat.index)
			onBoat.left = onBoat.left or C.Countdown
		end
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
		elseif boat.left then
			if #boat.members >= C.Seats then
				boat.left = math.min(boat.left, C.FullCountdown)
			end
			boat.left -= dt
			if boat.left <= 0 then
				launch(boat)
			end
		end
		updateSign(boat)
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
	for _, attr in { "InLobby", "Class", "BestDay" } do
		player:GetAttributeChangedSignal(attr):Connect(function()
			updateBadge(player)
		end)
	end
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
		if class and now - (lastClass[player] or 0) >= 0.5 then
			lastClass[player] = now
			SaveService.SetClass(player, class.Id)
			updateBadge(player)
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
			tick(task.wait(step))
		end
	end)
end

return LobbyService
