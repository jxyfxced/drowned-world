--!strict
-- Ghosts in the Private dome (brother A 2026-12-12: "if 2 different parties are in private dome anyone else in dome
-- is the avatars as transparent ghost"; "everyone dome is regular"). Looks only, on this client: while you stand in a
-- 🔒 PRIVATE dome, players in that same dome who are in a different Roblox party (player attribute "PartyKey", set by
-- LobbyService from Player.PartyId) show see-through, with their gull. Two players in no party (key "") are one group.
-- Everything goes back to normal when either of you steps out. Config.LOBBY.GhostTransparency.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))

local me = Players.LocalPlayer
local GHOST = (Config.LOBBY :: any).GhostTransparency or 0.7

local ghosted: { [Instance]: boolean } = {} -- parts / decals we faded

local function privateIndex(): number?
	local idx = me:GetAttribute("LobbyBoat")
	if me:GetAttribute("InLobby") ~= true or type(idx) ~= "number" then
		return nil
	end
	local lobby = workspace:FindFirstChild("Lobby")
	local boats = lobby and lobby:FindFirstChild("Boats")
	if not boats then
		return nil
	end
	for _, b in boats:GetChildren() do
		if b:GetAttribute("Index") == idx then
			return if b:GetAttribute("Kind") == "Private" then idx else nil
		end
	end
	return nil
end

local function fade(model: Instance?, want: { [Instance]: boolean })
	if not model then
		return
	end
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") or d:IsA("Decal") then
			want[d] = true
		end
	end
end

while true do
	task.wait(0.3)
	local want: { [Instance]: boolean } = {}
	local idx = privateIndex()
	if idx then
		local mine = me:GetAttribute("PartyKey") or ""
		local pets = workspace:FindFirstChild("Pets")
		for _, p in Players:GetPlayers() do
			if p ~= me and p:GetAttribute("LobbyBoat") == idx and (p:GetAttribute("PartyKey") or "") ~= mine then
				fade(p.Character, want)
				fade(pets and pets:FindFirstChild(`Pet_{p.UserId}`), want)
			end
		end
	end
	for d in want do
		if d.Parent then
			(d :: any).LocalTransparencyModifier = GHOST
			ghosted[d] = true
		end
	end
	for d in ghosted do
		if not want[d] then
			if d.Parent then
				(d :: any).LocalTransparencyModifier = 0
			end
			ghosted[d] = nil
		end
	end
end
