--!strict
-- LookRetry: a real look whose load failed is tried again later instead of keeping the old look all session (a new
-- asset can still be "processing"). LookRetry.Later(key, fn) runs fn after 30 s, at most 3 times per key; it returns
-- false (and does nothing) once the tries are used up.
local LookRetry = {}

local tries: { [string]: number } = {}

function LookRetry.Later(key: string, fn: () -> ()): boolean
	local n = (tries[key] or 0) + 1
	tries[key] = n
	if n > 3 then
		return false
	end
	task.delay(30, fn)
	return true
end

return LookRetry
