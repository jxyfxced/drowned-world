--!strict
-- Which raid comes on which crew day (A-AI 2026-12-10). Brother A: "make certain raids on certain days not too early
-- in game", then "make raids around same days and depending on which type of raid". The hits: 99 Nights' cultists
-- start raiding camp around day 3-4; 100 Days at Sea has one special raid a night. So each raid kind has its own set
-- days (Config.RAID_DAYS), counted on the crew's own day (Player attribute RunDay), and two kinds never share a day.
-- Used by MimicService (raider boats), AlienService (saucers), StormNightService (no storm on a raid night) and the
-- dawn banner (SaveNotice).

local Config = require(script.Parent:WaitForChild("Config"))

local RaidDays = {}

local function on(day: number, s: { First: number, Every: number }): boolean
	return day >= s.First and (day - s.First) % s.Every == 0
end

-- "Raiders" (raider boats at night), "Aliens" (saucers), or nil for a normal night.
function RaidDays.Night(day: number): string?
	local d = Config.RAID_DAYS
	if on(day, d.Raiders) then
		return "Raiders"
	elseif on(day, d.Aliens) then
		return "Aliens"
	end
	return nil
end

-- A raider boat rows in at midday.
function RaidDays.DayBoat(day: number): boolean
	return on(day, Config.RAID_DAYS.DayBoat)
end

-- The words added to the dawn banner, or "" on a quiet day.
function RaidDays.Dawn(day: number): string
	local night = RaidDays.Night(day)
	if night == "Raiders" then
		return "⚠️ Raiders tonight!"
	elseif night == "Aliens" then
		return "🛸 Aliens tonight!"
	elseif RaidDays.DayBoat(day) then
		return "🚤 Raiders today!"
	end
	return ""
end

return RaidDays
