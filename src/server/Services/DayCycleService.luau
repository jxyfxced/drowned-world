--!strict
-- Server-wide day/night clock.
-- Publishes state on workspace attributes so every client can read it:
--   ServerDay (number), IsNight (boolean), CycleProgress (0..1 through the current day+night),
--   FogDay (true on a foggy morning until the fog lifts, Config.FOG_DAY)
-- NOTE: each crew's own day count (harbor saves) belongs in CrewService; see design.md §6.

local Lighting = game:GetService("Lighting")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))

local DayCycleService = {}

local nightEnded = Instance.new("BindableEvent")
-- Other services connect to this to react to a night being survived.
DayCycleService.NightEnded = nightEnded.Event

local serverDay = 1
local fogRng = Random.new()
local elapsed = 0
local boostUntil = 0
local boostMult = 1

local function setLighting(isNight: boolean, phaseProgress: number)
	-- Daylight maps to 06:00 -> 18:00, night maps to 18:00 -> 30:00 (06:00 next day).
	if isNight then
		Lighting.ClockTime = (18 + phaseProgress * 12) % 24
	else
		Lighting.ClockTime = 6 + phaseProgress * 12
	end
end

-- The server's run begins (LobbyService, the first crew sails): the clock starts again at morning of day 1, so the
-- crews that sail in the join window all start their first day together (brother A 2026-12-11).
function DayCycleService.StartRun()
	elapsed = 0
	serverDay = 1
	workspace:SetAttribute("ServerDay", serverDay)
	workspace:SetAttribute("FogDay", nil)
end

function DayCycleService.SetDay(day: number)
	if day ~= day or math.abs(day) == math.huge then
		return
	end
	serverDay = math.clamp(math.floor(day), 1, Config.TOTAL_DAYS)
	elapsed = 0
	workspace:SetAttribute("ServerDay", serverDay)
	workspace:SetAttribute("FogDay", nil)
	workspace:SetAttribute("IsNight", false)
	workspace:SetAttribute("CycleProgress", 0)
end

-- Smoothly accelerate calm daylight travel (MarinaHelm) until nightfall or duration ends.
function DayCycleService.BoostVoyage(seconds: number?, mult: number?): boolean
	if workspace:GetAttribute("IsNight") == true then
		return false
	end
	local now = os.clock()
	boostMult = math.clamp(mult or 2.5, 1, 5)
	boostUntil = math.max(boostUntil, now + math.clamp(seconds or 30, 5, 60))
	workspace:SetAttribute("VoyageBoost", true)
	return true
end

function DayCycleService.Init()
	workspace:SetAttribute("ServerDay", serverDay)
	workspace:SetAttribute("IsNight", false)
	workspace:SetAttribute("CycleProgress", 0)
end

function DayCycleService.Start()
	local cycleLength = Config.DAY_SECONDS + Config.NIGHT_SECONDS

	RunService.Heartbeat:Connect(function(dt: number)
		local scale = 1
		if boostUntil > os.clock() and workspace:GetAttribute("IsNight") ~= true then
			scale = boostMult
		elseif workspace:GetAttribute("VoyageBoost") == true then
			boostUntil = 0
			workspace:SetAttribute("VoyageBoost", nil)
		end
		elapsed += dt * scale
		-- Studio tests only: set workspace attribute DebugElapsed (seconds into the day+night) to jump there.
		local jump = workspace:GetAttribute("DebugElapsed")
		if typeof(jump) == "number" and RunService:IsStudio() then
			elapsed = jump
			workspace:SetAttribute("DebugElapsed", nil)
		end

		while elapsed >= cycleLength do -- a long freeze can skip more than one cycle
			elapsed -= cycleLength
			serverDay += 1
			workspace:SetAttribute("ServerDay", serverDay)
			-- Fog days (Config.FOG_DAY): some mornings start in still fog that lifts later in the day.
			workspace:SetAttribute("FogDay", if fogRng:NextNumber() < Config.FOG_DAY.Chance then true else nil)
			nightEnded:Fire(serverDay)
		end

		if workspace:GetAttribute("FogDay") == true and elapsed >= Config.DAY_SECONDS * Config.FOG_DAY.ClearAt then
			workspace:SetAttribute("FogDay", nil) -- the fog lifts
		end
		-- Studio tests only: workspace attribute DebugFog = true starts a fog morning now.
		if workspace:GetAttribute("DebugFog") == true and RunService:IsStudio() then
			workspace:SetAttribute("DebugFog", nil)
			workspace:SetAttribute("FogDay", true)
		end

		local isNight = elapsed >= Config.DAY_SECONDS
		local phaseProgress = if isNight
			then (elapsed - Config.DAY_SECONDS) / Config.NIGHT_SECONDS
			else elapsed / Config.DAY_SECONDS

		if workspace:GetAttribute("IsNight") ~= isNight then
			workspace:SetAttribute("IsNight", isNight)
		end
		workspace:SetAttribute("CycleProgress", elapsed / cycleLength)
		setLighting(isNight, phaseProgress)
	end)
end

return DayCycleService
