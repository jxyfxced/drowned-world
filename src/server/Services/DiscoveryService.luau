--!strict
-- Discovery feed (A-AI, 2026-12-09; brother A: "a log showing when you or your crew finds a new place, not other
-- people in the game"). The first time anyone on a crew raft reaches a place, every member of THAT crew gets a
-- feed line ("You found Seashell Apartments!" / "Sam found Seashell Apartments!") and a Ship's Log entry. Nobody else.
-- Server decides from where the character really is; the client only shows the line.
-- Remotes.Discovery: server -> client FireClient("Found", { Title, Icon, By (display name), Mine (boolean) }).
-- Hidden until found (brother A 2026-12-09: "things aren't logoed until discovered in the run"): the crew raft gets
-- attribute "Found_<PlaceName>" = true and "PlacesFound" = how many; compass and markers show ❓ until then.
-- Mom's trail: a found place in Config.MOM.Trail adds 1 to raft attribute "MomTrail" (MomTrail.client shows it).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local Places = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Places"))
local RaftService = require(script.Parent:WaitForChild("RaftService"))
local ShipsLogService = require(script.Parent:WaitForChild("ShipsLogService"))

local DiscoveryService = {}

local remote: RemoteEvent
local found: { [Model]: { [string]: boolean } } = {} -- raft -> place names that crew has found
local radius: { [string]: number } = {}

local function radiusOf(entry: Places.Entry): number
	local r = radius[entry.Name]
	if not r then
		r = math.max(30, Places.Radius(entry) + 8)
		radius[entry.Name] = r
	end
	return r
end

local function crewOf(raft: Model): { Player }
	local list = {}
	for _, p in Players:GetPlayers() do
		if RaftService.GetPlayRaft(p) == raft then
			table.insert(list, p)
		end
	end
	return list
end

local function check(player: Player)
	local raft = RaftService.GetPlayRaft(player)
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not raft or not root then
		return
	end
	local x, z = raft:GetAttribute("OriginX"), raft:GetAttribute("OriginZ")
	if typeof(x) ~= "number" or typeof(z) ~= "number" then
		return
	end
	local set = found[raft]
	if not set then
		set = {}
		found[raft] = set
	end
	local origin = Places.TownOf(raft) or Vector3.new(x, 0, z) -- places sit round the town centre
	for _, entry in Places.MapList() do
		if set[entry.Name] then
			continue
		end
		local centre = origin + Places.Offset(entry.Bearing, entry.Distance)
		local d = Vector3.new(root.Position.X - centre.X, 0, root.Position.Z - centre.Z).Magnitude
		if d <= radiusOf(entry) then
			set[entry.Name] = true
			raft:SetAttribute("Found_" .. entry.Name, true)
			local n = 0
			for _ in set do
				n += 1
			end
			raft:SetAttribute("PlacesFound", n)
			-- Mom's trail (Config.MOM.Trail, docs/story.md "Mom's story"): the thing she left at this place
			local keepsake = (Config.MOM.Trail :: any)[entry.Title]
			if keepsake then
				raft:SetAttribute("MomTrail", (tonumber(raft:GetAttribute("MomTrail")) or 0) + 1)
			end
			for _, mate in crewOf(raft) do
				if keepsake then
					ShipsLogService.AddEntry(mate, string.format("Mom left something at %s: %s", entry.Title, keepsake.Thing))
				end
				remote:FireClient(mate, "Found", {
					Title = entry.Title,
					Icon = entry.Icon,
					By = player.DisplayName,
					Mine = mate == player,
				})
				ShipsLogService.AddEntry(mate, string.format("%s found %s.", if mate == player then "I" else player.DisplayName, entry.Title))
			end
		end
	end
end

function DiscoveryService.Init()
	local remotes = ReplicatedStorage:FindFirstChild("Remotes")
	if not remotes then
		remotes = Instance.new("Folder")
		remotes.Name = "Remotes"
		remotes.Parent = ReplicatedStorage
	end
	remote = Instance.new("RemoteEvent")
	remote.Name = "Discovery"
	remote.Parent = remotes
end

function DiscoveryService.Start()
	task.spawn(function()
		while true do
			task.wait(Config.DISCOVERY_CHECK_SECONDS)
			for _, p in Players:GetPlayers() do
				check(p)
			end
			for raft in found do
				if not raft.Parent then
					found[raft] = nil
				end
			end
		end
	end)
end

return DiscoveryService
