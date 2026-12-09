--!strict
-- Hit markers (A-AI, 2026-12-09; brother A: "make sure weapons show the damage done as in hit markers").
-- A service that landed a hit calls HitMarkerService.Show(player, worldPosition, amount or text); the hitter's
-- screen pops the number there (HitMarkers.client.luau). Only shows what the server already decided.
-- Remotes.HitMarker: server -> client FireClient(position: Vector3, what: number | string)

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local HitMarkerService = {}

local remote: RemoteEvent? = nil

function HitMarkerService.Show(player: Player, position: Vector3, what: number | string)
	if remote and player.Parent then
		remote:FireClient(player, position, what)
	end
end

function HitMarkerService.Init()
	local remotes = ReplicatedStorage:FindFirstChild("Remotes")
	if not remotes then
		remotes = Instance.new("Folder")
		remotes.Name = "Remotes"
		remotes.Parent = ReplicatedStorage
	end
	local r = Instance.new("RemoteEvent")
	r.Name = "HitMarker"
	r.Parent = remotes
	remote = r
end

function HitMarkerService.Start() end

return HitMarkerService
