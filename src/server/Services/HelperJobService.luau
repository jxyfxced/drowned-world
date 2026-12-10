--!strict
-- Saved helpers do their job on the crew's raft (brother A 2026-12-09: helpers that work for you).
-- Nurse June heals, Grandpa Joe mends the raft, Coach Dale hands out snacks, Mo hands out cold treats, Rosa
-- catches fish for the crew. Tunables: Config.HELPER_JOBS. A job runs only when it helps someone.
-- The crew model in workspace.Camps gets attribute "JobPop" = "<icon>|<sound>|<userId,userId>|<n>" each time;
-- HelperJobs.client shows the icon flying to those players and plays the sound. No words.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local CrewService = require(script.Parent:WaitForChild("CrewService"))
local CampService = require(script.Parent:WaitForChild("CampService"))
local RaftService = require(script.Parent:WaitForChild("RaftService"))
local SurvivalService = require(script.Parent:WaitForChild("SurvivalService"))
local InventoryService = require(script.Parent:WaitForChild("InventoryService"))

local HelperJobService = {}

local C = (Config :: any).HELPER_JOBS
local lastRun: { [Model]: number } = {}
local pops = 0

local function ownerOf(raft: Model): Player?
	local id = raft:GetAttribute("OwnerUserId")
	return if typeof(id) == "number" then Players:GetPlayerByUserId(id) else nil
end

-- Crew members of the raft's owner who are alive and near the helper.
local function nearCrew(raft: Model, at: Vector3): { Player }
	local owner = ownerOf(raft)
	if not owner then
		return {}
	end
	local out = {}
	for _, p in CrewService.GetMembers(owner) do
		local char = p.Character
		local hum = char and char:FindFirstChildOfClass("Humanoid")
		local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
		if hum and root and hum.Health > 0 and (root.Position - at).Magnitude <= C.Range then
			table.insert(out, p)
		end
	end
	return out
end

local function below(p: Player, attr: string, max: number, frac: number): boolean
	local v = p:GetAttribute(attr)
	return typeof(v) == "number" and v < max * frac
end

-- Does the job once. Returns who it helped (empty = nothing to do).
local function work(raft: Model, job: any, at: Vector3): { Player }
	local helped = {}
	if job.Kind == "Mend" then
		local piece = RaftService.Mend(raft, job.Amount)
		if piece then
			local owner = ownerOf(raft)
			for _, p in nearCrew(raft, at) do
				table.insert(helped, p)
			end
			if #helped == 0 and owner then
				table.insert(helped, owner)
			end
		end
		return helped
	end
	for _, p in nearCrew(raft, at) do
		if job.Kind == "Heal" then
			local hum = (p.Character :: Model):FindFirstChildOfClass("Humanoid") :: Humanoid
			if hum.Health < hum.MaxHealth * job.Below then
				hum.Health = math.min(hum.Health + job.Amount, hum.MaxHealth)
				table.insert(helped, p)
			end
		elseif job.Kind == "Food" then
			if below(p, "Hunger", Config.MAX_HUNGER, job.Below) then
				SurvivalService.Eat(p, job.Amount)
				table.insert(helped, p)
			end
		elseif job.Kind == "Drink" then
			if below(p, "Thirst", Config.MAX_THIRST, job.Below) then
				SurvivalService.Drink(p, job.Amount)
				table.insert(helped, p)
			end
		elseif job.Kind == "Fish" then
			local fish = job.Fish[math.random(1, #job.Fish)]
			if InventoryService.HasRoom(p, fish) and InventoryService.Add(p, fish, job.Amount) > 0 then
				table.insert(helped, p)
			end
		end
	end
	return helped
end

local function tick()
	local folder = workspace:FindFirstChild("Camps")
	local rafts = workspace:FindFirstChild("Rafts")
	if not (folder and rafts) then
		return
	end
	local now = os.clock()
	for _, crew in folder:GetChildren() do
		local who = crew:GetAttribute("Crew")
		local job = typeof(who) == "string" and C.Jobs[who]
		local npc = crew:FindFirstChild("Helper") :: Model?
		local raft = rafts:FindFirstChild(tostring(crew:GetAttribute("RaftName"))) :: Model?
		if job and npc and raft and now - (lastRun[crew] or 0) >= job.Seconds then
			lastRun[crew] = now
			local helped = work(raft, job, npc:GetPivot().Position)
			if #helped > 0 then
				local ids = {}
				for _, p in helped do
					table.insert(ids, tostring(p.UserId))
				end
				pops += 1
				crew:SetAttribute("JobPop", `{job.Icon}|{job.Sound}|{table.concat(ids, ",")}|{pops}`)
				CampService.Pose(npc, job.Pose)
				task.delay(1.6, function()
					if npc.Parent then
						CampService.Pose(npc, "Idle")
					end
				end)
			end
		end
	end
	for crew in lastRun do
		if not crew.Parent then
			lastRun[crew] = nil
		end
	end
end

function HelperJobService.Init() end

function HelperJobService.Start()
	if not (C and C.Enabled) then
		return
	end
	task.spawn(function()
		while true do
			task.wait(1)
			local ok, err = pcall(tick)
			if not ok then
				warn("HelperJobService:", err)
			end
		end
	end)
end

return HelperJobService
