--!strict
-- One shared line picker for people's talk (a/npc-voices, boss 2026-12-13: "less repetitive npc voices - especially if
-- you interacted with them already"). Server and client both use it.
--   LinePicker.Pick(owner, kind, lines) -> string?
--       A shuffle bag per (owner, kind): every line once, in a random order, before any line comes again, and never the
--       same line twice in a row (also across bags). owner = anything (an NPC model, a player, a string); models and
--       players are forgotten when nothing else holds them (weak keys).
--   LinePicker.Seen(owner, kind) -> boolean   true once this (owner, kind) has been marked
--   LinePicker.Mark(owner, kind)              remember "this happened" (e.g. "met", "heard the intro")

local LinePicker = {}

type Bag = { order: { string }, last: string?, src: { string } }

local bags: { [any]: { [string]: Bag } } = setmetatable({}, { __mode = "k" }) :: any
local marks: { [any]: { [string]: boolean } } = setmetatable({}, { __mode = "k" }) :: any
local rng = Random.new()

local function refill(bag: Bag)
	local order = table.clone(bag.src)
	for i = #order, 2, -1 do
		local j = rng:NextInteger(1, i)
		order[i], order[j] = order[j], order[i]
	end
	-- the next line out is order[#order]: not the one just said
	if #order > 1 and order[#order] == bag.last then
		order[#order], order[1] = order[1], order[#order]
	end
	bag.order = order
end

function LinePicker.Pick(owner: any, kind: string, lines: { string }?): string?
	if not lines or #lines == 0 then
		return nil
	end
	local mine: { [string]: Bag } = bags[owner] or {}
	bags[owner] = mine
	local old: Bag? = mine[kind]
	local b: Bag
	if old and old.src == lines then
		b = old
	else
		b = { order = {}, last = if old then old.last else nil, src = lines }
		mine[kind] = b
	end
	if #b.order == 0 then
		refill(b)
	end
	local line = table.remove(b.order) :: string
	b.last = line
	return line
end

function LinePicker.Seen(owner: any, kind: string): boolean
	local m = marks[owner]
	return m ~= nil and m[kind] == true
end

function LinePicker.Mark(owner: any, kind: string)
	local m: { [string]: boolean } = marks[owner] or {}
	marks[owner] = m
	m[kind] = true
end

return LinePicker
