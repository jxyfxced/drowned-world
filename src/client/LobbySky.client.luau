--!strict
-- Lobby day and night (B-AI 2026-12-09; brother A: "time can change in lobby"). Display only: nothing is sent to the
-- server or decides anything. Lighting is shared by the whole server and DayCycleService drives it for the sea, so
-- while this player stands on the Dock (player attribute "InLobby") this client keeps Lighting.ClockTime on its own
-- slow Dock clock (Config.LOBBY_SKY). The clock counts from server time, so everyone on the Dock sees the same hour.
-- Look.client blends the sky colours, fog and shadows from ClockTime as usual. Leaving the Dock hands the sky back
-- to the sea clock (the server's next ClockTime replicates in).

local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))

local C = Config.LOBBY_SKY
local player = Players.LocalPlayer

if not C or not C.Enabled then
	return
end

-- The Dock hour (0..24) now: daylight maps to 06:00 -> 18:00, night to 18:00 -> 06:00, like DayCycleService.
local function dockClock(): number
	local cycle = C.DaySeconds + C.NightSeconds
	local t = (workspace:GetServerTimeNow() + C.Offset * cycle) % cycle
	if t < C.DaySeconds then
		return 6 + t / C.DaySeconds * 12
	end
	return (18 + (t - C.DaySeconds) / C.NightSeconds * 12) % 24
end

local function onDock(): boolean
	return player:GetAttribute("InLobby") == true
end

local function apply()
	if not onDock() then
		return
	end
	local want = dockClock()
	if math.abs(Lighting.ClockTime - want) > 0.001 then
		Lighting.ClockTime = want
	end
end

-- Every frame before rendering, and again right after the server's clock replicates in, so Look.client (Heartbeat)
-- and the renderer both see the Dock hour.
RunService:BindToRenderStep("LobbySky", Enum.RenderPriority.First.Value, apply)
Lighting:GetPropertyChangedSignal("ClockTime"):Connect(apply)
