--!strict
-- Little enemies come with the bosses (brother A 2026-12-09). While a boss fight runs, mutants from
-- Config.BOSS_MINIONS keep coming where the crew fights: on Big Sal's roof (workspace.HoodBosses.<raft>, State =
-- "Fight") or on the crew raft for the sea boss (workspace.SetPieces landmark, BossState = "Fight"). Up to N of each
-- kind alive, a new one every RespawnSeconds; all go away when the fight ends (won, lost or left).
-- Uses MutantService.Spawn / Clear with group "BossMin_<raft name>".

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local MutantService = require(script.Parent:WaitForChild("MutantService"))

local BossMinionService = {}

local C = (Config :: any).BOSS_MINIONS

type Fight = { kind: string, area: any, group: string, last: number }
local fights: { [Instance]: Fight } = {}

local function count(group: string, line: string): number
	local n = 0
	local folder = workspace:FindFirstChild("Mutants")
	for _, m in if folder then folder:GetChildren() else {} do
		if m:GetAttribute("Group") == group and m:GetAttribute("Line") == line and m:GetAttribute("State") ~= "Beaten" then
			n += 1
		end
	end
	return n
end

-- Where the minions walk: a flat area { cf = deck-top centre, half = Vector2 }.
local function areaFor(kind: string, boss: Instance): any?
	local info = C[kind]
	if kind == "BigSal" and boss:IsA("Model") then
		local box, size = boss:GetBoundingBox()
		local feet = box.Position - Vector3.new(0, size.Y / 2, 0)
		return { cf = CFrame.new(feet), half = info.Half }
	end
	local rafts = workspace:FindFirstChild("Rafts")
	local raft = rafts and rafts:FindFirstChild(tostring(boss:GetAttribute("RaftName")))
	if not raft and rafts and boss:IsA("Model") then
		-- No RaftName: the nearest raft fighting this boss.
		local best = math.huge
		for _, r in rafts:GetChildren() do
			local ox, oz = r:GetAttribute("OriginX"), r:GetAttribute("OriginZ")
			if r:GetAttribute("BossFight") == kind and typeof(ox) == "number" and typeof(oz) == "number" then
				local d = (Vector3.new(ox, 0, oz) - boss:GetPivot().Position * Vector3.new(1, 0, 1)).Magnitude
				if d < best then
					raft, best = r, d
				end
			end
		end
	end
	if raft then
		local ox, oz = raft:GetAttribute("OriginX"), raft:GetAttribute("OriginZ")
		if typeof(ox) == "number" and typeof(oz) == "number" then
			local top = Config.RAFT_DECK_Y + Config.RAFT_PIECE_THICKNESS / 2
			return { cf = CFrame.new(ox, top, oz), half = info.Half }
		end
	end
	return nil
end

local function stop(boss: Instance)
	local f = fights[boss]
	if f then
		fights[boss] = nil
		MutantService.Clear(f.group)
	end
end

local function onState(boss: Instance, kind: string, state: any)
	if state == "Fight" then
		if fights[boss] then
			return
		end
		local area = areaFor(kind, boss)
		if area then
			local raftName = tostring(boss:GetAttribute("RaftName") or boss:GetFullName())
			fights[boss] = { kind = kind, area = area, group = "BossMin_" .. raftName, last = 0 }
		end
	else
		stop(boss)
	end
end

local function watch(boss: Instance, kind: string, attr: string)
	boss:GetAttributeChangedSignal(attr):Connect(function()
		onState(boss, kind, boss:GetAttribute(attr))
	end)
	boss.Destroying:Connect(function()
		stop(boss)
	end)
	onState(boss, kind, boss:GetAttribute(attr))
end

local function topUp()
	local now = os.clock()
	for boss, f in fights do
		if not boss.Parent then
			stop(boss)
		elseif now - f.last >= C.RespawnSeconds then
			for _, s in C[f.kind].Spawn do
				if count(f.group, s.Line) < s.N then
					local at = Vector2.new(
						(math.random() * 2 - 1) * f.area.half.X * 0.8,
						(math.random() * 2 - 1) * f.area.half.Y * 0.8
					)
					if MutantService.Spawn(s.Line, s.Stage, f.area, f.group, at) then
						f.last = now
						break -- one new minion per wait
					end
				end
			end
		end
	end
end

function BossMinionService.Init() end

function BossMinionService.Start()
	if not (C and C.Enabled) then
		return
	end
	task.spawn(function()
		local hood = workspace:WaitForChild("HoodBosses", 60)
		if hood then
			for _, b in hood:GetChildren() do
				watch(b, "BigSal", "State")
			end
			hood.ChildAdded:Connect(function(b)
				task.defer(watch, b, "BigSal", "State")
			end)
		end
	end)
	task.spawn(function()
		local sets = workspace:WaitForChild("SetPieces", 60)
		if sets then
			local function add(b: Instance)
				local id = b:GetAttribute("BossId")
				if typeof(id) == "string" and C[id] then
					watch(b, id, "BossState")
				elseif id == nil then
					b:GetAttributeChangedSignal("BossId"):Once(function()
						add(b)
					end)
				end
			end
			for _, b in sets:GetChildren() do
				add(b)
			end
			sets.ChildAdded:Connect(function(b)
				task.defer(add, b)
			end)
		end
	end)
	task.spawn(function()
		while true do
			task.wait(1)
			local ok, err = pcall(topUp)
			if not ok then
				warn("BossMinionService:", err)
			end
		end
	end)
end

return BossMinionService
