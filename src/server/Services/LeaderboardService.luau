--!strict
-- Leaderboards (A-AI 2026-12-09; brother A: "lobby should have ... leaderboards"). Config.LOBBY Board*.
--
-- * leaderstats "Best Day" (the player list's Here tab).
-- * OrderedDataStores "BestDay_v1" and "Wins_v1", key tostring(UserId), one number per player, written on join and
--   whenever BestDay / Wins change (SaveService sets those attributes). Brothers can register "BestDay_v1" in Creator
--   Hub for the built-in Friends/Global tab (needs a published game).
-- * The Dock's board (a part tagged "LobbyBoard" with SurfaceGui SignFront: Title, Line1..LineN; LobbyService clones
--   the Dock first, or builds a plain board) swaps between 🏆 Best Day and 👑 Wins every Config.LOBBY.BoardSeconds.
--   Reads are pcall'd; with no DataStore access (test copies) it shows the players in this server.

local CollectionService = game:GetService("CollectionService")
local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))

local C = Config.LOBBY

local LeaderboardService = {}

type Row = { name: string, value: number }
type Board = { attr: string, title: string, store: OrderedDataStore?, rows: { Row }, readAt: number }

local boards: { Board } = {
	{ attr = "BestDay", title = "🏆 Best Day", store = nil, rows = {}, readAt = -math.huge },
	{ attr = "Wins", title = "👑 Wins", store = nil, rows = {}, readAt = -math.huge },
}
local names: { [number]: string } = {}
local written: { [Player]: { [string]: number } } = {}

local function count(v: any): number
	return if typeof(v) == "number" and v == v and v >= 0 and v < math.huge then math.floor(v) else 0
end

local function nameOf(userId: number): string
	if names[userId] then
		return names[userId]
	end
	local ok, name = pcall(Players.GetNameFromUserIdAsync, Players, userId)
	names[userId] = if ok and typeof(name) == "string" then name else "Sailor"
	return names[userId]
end

local function write(player: Player, board: Board)
	local value = count(player:GetAttribute(board.attr))
	local done = written[player]
	if not done or done[board.attr] == value or not board.store then
		return
	end
	done[board.attr] = value
	local store = board.store
	task.spawn(function()
		local ok, err = pcall(function()
			store:UpdateAsync(tostring(player.UserId), function(old: any)
				return math.max(count(old), value)
			end)
		end)
		if not ok then
			warn(`[LeaderboardService] {board.attr} write failed: {err}`)
		end
	end)
end

local function read(board: Board)
	local rows: { Row } = {}
	local ok = false
	if board.store then
		local store = board.store
		ok = pcall(function()
			local page = store:GetSortedAsync(false, C.BoardRows):GetCurrentPage()
			for _, item in page do
				local id = tonumber(item.key)
				if id and count(item.value) > 0 then
					table.insert(rows, { name = nameOf(id), value = count(item.value) })
				end
			end
		end)
	end
	if not ok then
		-- No DataStore (test copy / outage): the players here.
		table.clear(rows)
		for _, p in Players:GetPlayers() do
			table.insert(rows, { name = p.DisplayName, value = count(p:GetAttribute(board.attr)) })
		end
		table.sort(rows, function(a, b)
			return a.value > b.value
		end)
	end
	board.rows = rows
	board.readAt = if ok then os.clock() else -math.huge -- the fallback is cheap: refresh it each swap
end

-- A board with a "Stat" attribute (lobby v2: one board per list) always shows that list; one without swaps.
local function show(board: Board, swapping: boolean)
	for _, part in CollectionService:GetTagged("LobbyBoard") do
		local gui = part:FindFirstChild("SignFront")
		local stat = part:GetAttribute("Stat")
		if not gui or (stat ~= nil and stat ~= board.attr) or (stat == nil and not swapping) then
			continue
		end
		local title = gui:FindFirstChild("Title", true)
		if title and title:IsA("TextLabel") and stat == nil then
			title.Text = board.title
		end
		for i = 1, C.BoardRows do
			local line = gui:FindFirstChild(`Line{i}`, true)
			if line and line:IsA("TextLabel") then
				local row = board.rows[i]
				local medal = if i == 1 then "🥇" elseif i == 2 then "🥈" elseif i == 3 then "🥉" else `{i}.`
				line.Text = if row then `{medal} {row.name}  {row.value}` else ""
			end
		end
	end
end

local function onPlayerAdded(player: Player)
	written[player] = {}
	local stats = Instance.new("Folder")
	stats.Name = "leaderstats"
	local best = Instance.new("IntValue")
	best.Name = "Best Day"
	best.Value = count(player:GetAttribute("BestDay"))
	best.Parent = stats
	stats.Parent = player
	for _, board in boards do
		player:GetAttributeChangedSignal(board.attr):Connect(function()
			if board.attr == "BestDay" then
				best.Value = count(player:GetAttribute("BestDay"))
			end
			if player:GetAttribute("DataLoaded") == true then
				write(player, board)
			end
		end)
	end
	local function loaded()
		if player:GetAttribute("DataLoaded") == true then
			for _, board in boards do
				write(player, board)
			end
		end
	end
	player:GetAttributeChangedSignal("DataLoaded"):Connect(loaded)
	loaded()
end

function LeaderboardService.Init() end

function LeaderboardService.Start()
	for _, board in boards do
		local ok, store = pcall(DataStoreService.GetOrderedDataStore, DataStoreService, board.attr .. "_v1")
		board.store = if ok then store else nil
	end
	Players.PlayerAdded:Connect(onPlayerAdded)
	for _, p in Players:GetPlayers() do
		task.spawn(onPlayerAdded, p)
	end
	Players.PlayerRemoving:Connect(function(p)
		written[p] = nil
	end)
	task.spawn(function()
		local i = 1
		while true do
			-- Global reads every BoardRefresh; the in-server fallback is cheap, so refresh it each swap.
			for j, board in boards do
				if os.clock() - board.readAt >= C.BoardRefresh then
					read(board)
				end
				show(board, j == i)
			end
			task.wait(C.BoardSeconds)
			i = i % #boards + 1
		end
	end)
end

return LeaderboardService
