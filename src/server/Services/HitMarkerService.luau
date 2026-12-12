--!strict
-- Hit markers (A-AI, 2026-12-09; brother A: "make sure weapons show the damage done as in hit markers").
-- A service that landed a hit calls HitMarkerService.Show(player, worldPosition, amount or text); the hitter's
-- screen pops the number there (HitMarkers.client.luau). Only shows what the server already decided.
-- Remotes.HitMarker: server -> client FireClient(position: Vector3, what: number | string, icon: string?, power: number?)
-- A number carries the hitter's weapon (brother A: "hit marker should show the damage done based on weapon"): its icon
-- pops next to the number, and a stronger weapon makes a bigger, hotter-coloured number.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local HitMarkerService = {}

local remote: RemoteEvent? = nil

local gear: any = nil
local function weaponOf(player: Player): (string?, number?)
	if not gear then
		local m = script.Parent:FindFirstChild("GearService")
		gear = if m then require(m :: ModuleScript) else false
	end
	if not gear then
		return nil, nil
	end
	local ok, w = pcall(gear.WeaponOf, player)
	if ok and w then
		return w.Icon, w.Power
	end
	return nil, nil
end

-- noFeel: a number that is not this player's own swing (their pet dog's bite): no hit-stop / camera punch.
function HitMarkerService.Show(player: Player, position: Vector3, what: number | string, noFeel: boolean?)
	if remote and player.Parent then
		if typeof(what) == "number" then
			local icon, power = weaponOf(player)
			remote:FireClient(player, position, what, icon, power)
			-- a number is a landed hit: hit-stop, camera punch and a spark on the hitter's screen
			local feel = script.Parent:FindFirstChild("CombatFeelService")
			if feel and not noFeel then
				(require(feel :: ModuleScript) :: any).Landed(player, position)
			end
		else
			remote:FireClient(player, position, what)
		end
	end
end

-- What one hit of this player's weapon does (for one-hit things like an iguana flop).
function HitMarkerService.WeaponHit(player: Player, base: number): number
	if not gear then
		weaponOf(player)
	end
	if gear then
		local ok, n = pcall(gear.Damage, player, base)
		if ok and typeof(n) == "number" then
			return n
		end
	end
	return base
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
