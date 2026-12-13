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
	if not onDock() or workspace:FindFirstChild("CutsceneSet") then
		return -- a film holds its own sun (CineOpening)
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
-- torches", "give torches a better light it gives off but doesn't cause lag"): each flame, its light and its halo
-- flicker smoothly on their own beat. Real lights (torches and the quay lamps, tag LobbyLamp) are on only after dark:
-- by day they only washed the sand out yellow and cost frames. ~30 times a second, only while you're on the Dock.
local wasDark: boolean? = nil
type Torch = { flame: BasePart, light: PointLight?, halo: BillboardGui?, seed: number }
local torches: { Torch } = {}
local lamps: { PointLight } = {}
local function addTorch(flame: Instance)
	if not flame:IsA("BasePart") then
		return
	end
	local halo = flame:FindFirstChild("Glow")
	table.insert(torches, {
		flame = flame,
		light = flame:FindFirstChildOfClass("PointLight"),
		halo = if halo and halo:IsA("BillboardGui") then halo else nil,
		seed = #torches * 1.37 + 0.5,
	})
	wasDark = nil -- show or hide this torch's light and halo on the next beat
end
local function addLamp(bulb: Instance)
	local light = bulb:FindFirstChildOfClass("PointLight")
	if light then
		table.insert(lamps, light)
		wasDark = nil
	end
end
for _, f in CollectionService:GetTagged("LobbyTorch") do
	addTorch(f)
end
CollectionService:GetInstanceAddedSignal("LobbyTorch"):Connect(addTorch)
for _, b in CollectionService:GetTagged("LobbyLamp") do
	addLamp(b)
end
CollectionService:GetInstanceAddedSignal("LobbyLamp"):Connect(addLamp)

local flickerWait = 0
RunService.Heartbeat:Connect(function(dt: number)
	flickerWait -= dt
	if flickerWait > 0 or #torches + #lamps == 0 or not onDock() then
		return
	end
	flickerWait = 1 / 30
	local t = os.clock()
	local hour = Lighting.ClockTime
	local dark = hour < 6.4 or hour > 17.6
	local switch = dark ~= wasDark
	wasDark = dark
	if switch then
		for _, l in lamps do
			l.Enabled = dark
		end
	end
	for i = #torches, 1, -1 do
		local tr = torches[i]
		if not tr.flame.Parent then
			table.remove(torches, i)
			continue
		end
		-- two slow waves and a quick one: a calm flame with small jumps, never a strobe
		local n = math.noise(t * 1.6, tr.seed) * 0.6 + math.noise(t * 5.5, tr.seed + 10) * 0.4
		tr.flame.Transparency = 0.15 + math.abs(n) * 0.3
		if switch then
			if tr.light then
				tr.light.Enabled = dark
			end
			if tr.halo then
				tr.halo.Enabled = dark
			end
		end
		if dark then
			if tr.light then
				tr.light.Brightness = 2.2 * (1 + n * 0.3)
				tr.light.Range = 24
			end
			if tr.halo then
				local k = 7 + n * 0.8
				tr.halo.Size = UDim2.new(k, 0, k, 0)
			end
		end
	end
end)
