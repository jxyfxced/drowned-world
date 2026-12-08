--!strict
-- Harbor saves with ProfileStore: raft layout, storage, day, Act, relics. See design.md §4.

local SaveService = {}

function SaveService.Init()
	-- TODO: create RemoteEvents, set up state (no yielding here)
end

function SaveService.Start()
	-- TODO: start loops and connections
end

return SaveService
