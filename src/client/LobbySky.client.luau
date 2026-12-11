--!strict
-- Lobby day and night (B-AI 2026-12-09; brother A: "time can change in lobby"). Display only: nothing is sent to the
-- server or decides anything. Lighting is shared by the whole server and DayCycleService drives it for the sea, so
-- while this player stands on the Dock (player attribute "InLobby") this client keeps Lighting.ClockTime on its own
-- slow Dock clock (Config.LOBBY_SKY). The clock counts from server time, so everyone on the Dock sees the same hour.
-- Look.client blends the sky colours, fog and shadows from ClockTime as usual. Leaving the Dock hands the sky back
-- to the sea clock (the server's next ClockTime replicates in).

local CollectionService = game:GetService("CollectionService")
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

-- Tiki torches on the Dock (tag LobbyTorch, built by LobbyWorld; brother A 2026-12-11: "add light to lobby like
-- torches"): each flame and its light flicker on their own beat, and glow brighter after dark. ~15 times a second,
-- only while you're on the Dock.
local torches: { { flame: BasePart, light: PointLight?, seed: number } } = {}
local function addTorch(flame: Instance)
	if flame:IsA("BasePart") then
		table.insert(torches, { flame = flame, light = flame:FindFirstChildOfClass("PointLight"), seed = #torches * 1.37 + 0.5 })
	end
end
for _, f in CollectionService:GetTagged("LobbyTorch") do
	addTorch(f)
end
CollectionService:GetInstanceAddedSignal("LobbyTorch"):Connect(addTorch)

local flickerWait = 0
RunService.Heartbeat:Connect(function(dt: number)
	flickerWait -= dt
	if flickerWait > 0 or #torches == 0 or not onDock() then
		return
	end
	flickerWait = 1 / 15
	local t = os.clock()
	local hour = Lighting.ClockTime
	local dark = hour < 6.3 or hour > 17.7
	local base = if dark then 2.6 else 1.2
	for i = #torches, 1, -1 do
		local tr = torches[i]
		if not tr.flame.Parent then
			table.remove(torches, i)
			continue
		end
		local n = math.noise(t * 3.5, tr.seed)
		tr.flame.Transparency = 0.15 + math.abs(n) * 0.35
		if tr.light then
			tr.light.Brightness = base * (1 + n * 0.45)
			tr.light.Range = if dark then 20 else 14
		end
	end
end)
