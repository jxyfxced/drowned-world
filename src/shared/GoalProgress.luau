--!strict
-- How far a player is on one goal step (Config.OBJECTIVE_STEPS), shared by ObjectiveService (decides) and
-- ObjectiveCard.client (draws). Attr forms:
--   "Item_Plank"        a player attribute (number)
--   "Fish_*"            the sum of every player attribute starting with "Fish_"
--   "Raft:FireLevel"    an attribute of the player's crew raft (true counts as 1)
--   "Raft#Pieces"       how many building pieces the crew raft has
local GoalProgress = {}

local function num(v: any): number
	return if typeof(v) == "number" then v elseif v == true then 1 else 0
end

function GoalProgress.Get(player: Player, attr: string, raft: Instance?): number
	if attr:sub(1, 5) == "Raft:" then
		return if raft then num(raft:GetAttribute(attr:sub(6))) else 0
	elseif attr == "Raft#Pieces" then
		local n = 0
		if raft then
			for _, d in raft:GetDescendants() do
				if d:GetAttribute("PieceType") ~= nil then
					n += 1
				end
			end
		end
		return n
	elseif attr:sub(-1) == "*" then
		local prefix = attr:sub(1, -2)
		local total = 0
		for name, value in player:GetAttributes() do
			if name:sub(1, #prefix) == prefix and typeof(value) == "number" then
				total += value
			end
		end
		return total
	end
	return num(player:GetAttribute(attr))
end

return GoalProgress
