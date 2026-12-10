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

-- brother A 2026-12-10: "in lobby it's mostly morning during real time day depending on the players' time and vice
-- versa for night, but only in lobby". C.LocalTime: the Dock sky follows this player's own clock (os.date on the
-- client is local time), bent so the daytime looks like morning: real (hour) -> sky (ClockTime), straight lines between.
local REAL_TO_SKY = C.RealToSky :: { { number } }

local function localClock(): number
	local d = os.date("*t")
	local h = d.hour + d.min / 60 + d.sec / 3600
	for i = 1, #REAL_TO_SKY - 1 do
		local a, b = REAL_TO_SKY[i], REAL_TO_SKY[i + 1]
		if h >= a[1] and h <= b[1] then
			local k = (h - a[1]) / math.max(0.001, b[1] - a[1])
			return (a[2] + (b[2] - a[2]) * k) % 24
		end
	end
	return h
end

-- The Dock hour (0..24) now: daylight maps to 06:00 -> 18:00, night to 18:00 -> 06:00, like DayCycleService.
local function dockClock(): number
	if C.LocalTime then
		return localClock()
	end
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
