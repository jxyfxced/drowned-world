--!strict
-- Ping wheel (tasks.md row 31 gap list, B-AI). A player pins a spot for their crew: "Look", "Danger", "Loot", "Help".
-- Remotes.Ping: client -> server (kind: string, at: Vector3); the server checks the kind, that `at` is a real number
-- within Config.PING.MaxRange of the player's character, and the cooldown. "Help" always goes on the player.
-- Then server -> client ("Show", fromUserId, fromName, kind, at) to every player with the same CrewId (sender too).
-- API:
--   PingService.Send(player, kind, at): (boolean, string?) -- the same checks; false + reason when refused (tests)

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))

local P = Config.PING
local PingService = {}

local remote: RemoteEvent
local lastAt: { [Player]: number } = {}

local function finite(v: Vector3): boolean
	return v.X == v.X and v.Y == v.Y and v.Z == v.Z and math.abs(v.X) < 1e6 and math.abs(v.Y) < 1e6 and math.abs(v.Z) < 1e6
end

function PingService.Send(player: Player, kind: any, at: any): (boolean, string?)
	if not P.Enabled then
		return false, "off"
	end
	if typeof(kind) ~= "string" or P.Kinds[kind] == nil then
		return false, "kind"
	end
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not root or not root:IsA("BasePart") then
		return false, "nobody"
	end
	local now = os.clock()
	if lastAt[player] and now - lastAt[player] < P.Cooldown then
		return false, "cooldown"
	end
	local spot: Vector3
	if P.Kinds[kind].AtSelf then
		spot = root.Position + Vector3.new(0, 3, 0)
	else
		if typeof(at) ~= "Vector3" or not finite(at) then
			return false, "spot"
		end
		if (at - root.Position).Magnitude > P.MaxRange then
			return false, "far"
		end
		spot = at
	end
	local crewId = player:GetAttribute("CrewId")
	if typeof(crewId) ~= "string" then
		return false, "crew"
	end
	lastAt[player] = now
	for _, other in Players:GetPlayers() do
		if other:GetAttribute("CrewId") == crewId then
			remote:FireClient(other, "Show", player.UserId, player.DisplayName, kind, spot)
		end
	end
	return true, nil
end

function PingService.Init()
	local remotes = ReplicatedStorage:FindFirstChild("Remotes")
	if not remotes then
		remotes = Instance.new("Folder")
		remotes.Name = "Remotes"
		remotes.Parent = ReplicatedStorage
	end
	remote = Instance.new("RemoteEvent")
	remote.Name = "Ping"
	remote.Parent = remotes
end

function PingService.Start()
	remote.OnServerEvent:Connect(function(player: Player, kind: any, at: any)
		PingService.Send(player, kind, at)
	end)
	Players.PlayerRemoving:Connect(function(player: Player)
		lastAt[player] = nil
	end)
end

return PingService
