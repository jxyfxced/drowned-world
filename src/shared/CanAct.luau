--!strict
-- Down or dead = hands off (brother A 2026-12-12: "make sure you can't do animations while you're down and dead.
-- Like, I'm still able to hit and change things"). One check for client and server:
--   CanAct.Check(player) -> false while the player is Downed (player attribute "Downed", DownedService) or has no
--   living character. A downed Humanoid keeps Health 1, so a plain Health > 0 check is not enough.
-- What is meant for the downed state (the Revive Shot, Exit, being helped up) does not go through this.
local CanAct = {}

function CanAct.Check(player: Player): boolean
	if player:GetAttribute("Downed") ~= nil then
		return false
	end
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	return humanoid ~= nil and humanoid.Health > 0
end

return CanAct
