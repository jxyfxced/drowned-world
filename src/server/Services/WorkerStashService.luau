--!strict
-- The worker crate (brother A phone test 2026-12-12: "I want the workers to actually get stuff out the water after you
-- get them. So when you come back, they are like you have materials ... they should just be faster as you upgrade
-- them. They shouldn't just be OP"). Tunables: Config.WORKER_STASH; the pulling itself: HelperJobService grab
-- (Config.HELPER_JOBS.Grab).
--
-- A wooden crate on the core floor (a Model "WorkerCrate" under the Core piece, tag "WorkerCrate", attribute
-- RaftName). What saved helpers pull from the water lands in it: raft attributes "WStash_<Item>" (counts),
-- "WStashTotal", "WStashMax". A full crate (Max) = the helpers rest until someone empties it.
-- Prompt "Take" (crew of that raft only): everything goes to the crew store at the bench (SupplyBenchService.Add).
-- Coming back: a player of the crew who was AwayDistance+ from the raft for AwaySeconds+ and comes back within
-- BackDistance gets Remotes.WorkerStash ("Back", { [item] = n }) when the crate got anything while they were out.
--   server -> client: ("Back", gains) | ("Took", gains)   (WorkerStash.client shows the card / toast)
-- Server API:
--   WorkerStashService.Add(raft, item, n): number   -- into the crate; returns how many fit
--   WorkerStashService.IsFull(raft): boolean
--   WorkerStashService.CratePos(raft): Vector3?     -- the crate's top (the helpers toss things in there)

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local RaftService = require(script.Parent:WaitForChild("RaftService"))
local SupplyBenchService = require(script.Parent:WaitForChild("SupplyBenchService"))

local WorkerStashService = {}

local S = (Config :: any).WORKER_STASH
local KEY = "WStash_"
local crates: { [Model]: Model } = {}
local event: RemoteEvent
-- Per player: when they went away from their raft, and what the crate had gathered by then (raft "WGot_<Item>").
type Away = { raft: Model, since: number, got: { [string]: number } }
local away: { [Player]: Away } = {}

local function total(raft: Model): number
	local n = raft:GetAttribute("WStashTotal")
	return if typeof(n) == "number" then n else 0
end

local function count(raft: Model, item: string): number
	local n = raft:GetAttribute(KEY .. item)
	return if typeof(n) == "number" then n else 0
end

-- How much the crate ever got (never goes down: the "while you were away" cue compares it).
local function gotSoFar(raft: Model): { [string]: number }
	local t = {}
	for _, item in Config.SUPPLY_MATERIALS do
		local n = raft:GetAttribute("WGot_" .. item)
		t[item] = if typeof(n) == "number" then n else 0
	end
	return t
end

local function setPrompt(raft: Model)
	local crate = crates[raft]
	local prompt = crate and crate:FindFirstChild("TakePrompt", true) :: ProximityPrompt?
	if prompt then
		prompt.Enabled = total(raft) > 0
	end
end

function WorkerStashService.Add(raft: Model, item: string, n: number): number
	if not (S and S.Enabled) or n <= 0 then
		return 0
	end
	local fit = math.min(n, S.Max - total(raft))
	if fit <= 0 then
		return 0
	end
	raft:SetAttribute(KEY .. item, count(raft, item) + fit)
	raft:SetAttribute("WGot_" .. item, (gotSoFar(raft)[item] or 0) + fit)
	raft:SetAttribute("WStashTotal", total(raft) + fit)
	setPrompt(raft)
	return fit
end

function WorkerStashService.IsFull(raft: Model): boolean
	return not (S and S.Enabled) or total(raft) >= S.Max
end

function WorkerStashService.CratePos(raft: Model): Vector3?
	local crate = crates[raft]
	if not (crate and crate.Parent) then
		return nil
	end
	local cf, size = crate:GetBoundingBox()
	return cf.Position + Vector3.new(0, size.Y / 2, 0)
end

local function part(parent: Instance, name: string, size: Vector3, cf: CFrame, color: Color3, material: Enum.Material): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = material
	p.Anchored = true
	p.CanCollide = false
	p.CanTouch = false
	p.CanQuery = false
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = parent
	return p
end

-- Empty the crate into the crew store.
local function take(player: Player, raft: Model)
	if RaftService.GetPlayRaft(player) ~= raft or total(raft) <= 0 then
		return
	end
	local gains: { [string]: number } = {}
	local left = 0
	for _, item in Config.SUPPLY_MATERIALS do
		local n = count(raft, item)
		if n > 0 then
			local put = SupplyBenchService.Add(raft, item, n)
			if put > 0 then
				gains[item] = put
			end
			raft:SetAttribute(KEY .. item, n - put)
			left += n - put
		end
	end
	raft:SetAttribute("WStashTotal", left)
	setPrompt(raft)
	event:FireClient(player, "Took", gains)
end

-- The crate: planks with dark bands, a fishing net hanging over one side.
local function build(raft: Model, core: BasePart)
	local old = crates[raft]
	if old then
		old:Destroy()
	end
	for _, item in Config.SUPPLY_MATERIALS do
		raft:SetAttribute(KEY .. item, 0)
	end
	raft:SetAttribute("WStashTotal", 0)
	raft:SetAttribute("WStashMax", S.Max)
	local cell = core.Size.X
	local base = core.CFrame * CFrame.new(cell * S.Spot.X, core.Size.Y / 2, cell * S.Spot.Z)
	local model = Instance.new("Model")
	model.Name = "WorkerCrate"
	model:SetAttribute("RaftName", raft.Name)
	local wood = Color3.fromRGB(176, 120, 70)
	local dark = Color3.fromRGB(96, 62, 36)
	local body = part(model, "Crate", Vector3.new(3.4, 2.2, 2.6), base * CFrame.new(0, 1.1, 0), wood, Enum.Material.WoodPlanks)
	body.CanCollide = true
	body.CanQuery = true
	for _, y in { 0.25, 1.95 } do
		part(model, "Band", Vector3.new(3.5, 0.3, 2.7), base * CFrame.new(0, y, 0), dark, Enum.Material.Wood)
	end
	for _, x in { -1.55, 1.55 } do
		part(model, "Post", Vector3.new(0.35, 2.3, 2.7), base * CFrame.new(x, 1.12, 0), dark, Enum.Material.Wood)
	end
	-- the hollow top: a dark inside so things look like they drop in
	part(model, "Inside", Vector3.new(2.9, 0.06, 2.1), base * CFrame.new(0, 2.22, 0), Color3.fromRGB(50, 34, 22), Enum.Material.SmoothPlastic)
	local net = part(model, "Net", Vector3.new(0.08, 1.6, 2.2), base * CFrame.new(1.76, 1.3, 0) * CFrame.Angles(0, 0, math.rad(-8)), Color3.fromRGB(70, 150, 110), Enum.Material.Fabric)
	net.Transparency = 0.25
	model.PrimaryPart = body
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "TakePrompt"
	prompt.ActionText = "Take"
	prompt.ObjectText = "Crew crate"
	prompt.HoldDuration = 0
	prompt.MaxActivationDistance = 10
	prompt.RequiresLineOfSight = false
	prompt.Enabled = false
	prompt.Parent = body
	prompt.Triggered:Connect(function(player)
		take(player, raft)
	end)
	model.Parent = core
	CollectionService:AddTag(model, "WorkerCrate")
	crates[raft] = model
end

local function watchRaft(raft: Instance)
	if not raft:IsA("Model") then
		return
	end
	local function onChild(child: Instance)
		if child:IsA("BasePart") and child:GetAttribute("PieceType") == "Core" then
			task.defer(build, raft, child)
		end
	end
	raft.ChildAdded:Connect(onChild)
	for _, child in raft:GetChildren() do
		onChild(child)
	end
	raft.AncestryChanged:Connect(function()
		if not raft.Parent then
			crates[raft] = nil
		end
	end)
end

-- Every second: who went away from their raft, and who came back to a crate with new things in it.
local function checkAway()
	local now = os.clock()
	for _, player in Players:GetPlayers() do
		local raft = RaftService.GetPlayRaft(player)
		local char = player.Character
		local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
		local ox, oz = if raft then raft:GetAttribute("OriginX") else nil, if raft then raft:GetAttribute("OriginZ") else nil
		if not raft or not root or typeof(ox) ~= "number" or typeof(oz) ~= "number" or not crates[raft] then
			continue
		end
		local d = Vector3.new(root.Position.X - ox, 0, root.Position.Z - oz).Magnitude
		local a = away[player]
		if a and a.raft ~= raft then
			away[player] = nil
			a = nil
		end
		if not a then
			if d >= S.AwayDistance then
				away[player] = { raft = raft, since = now, got = gotSoFar(raft) }
			end
		elseif d <= S.BackDistance then
			away[player] = nil
			if now - a.since >= S.AwaySeconds then
				local gains: { [string]: number } = {}
				local any = false
				for item, n in gotSoFar(raft) do
					local more = n - (a.got[item] or 0)
					if more > 0 then
						gains[item] = more
						any = true
					end
				end
				if any then
					event:FireClient(player, "Back", gains)
				end
			end
		end
	end
end

function WorkerStashService.Init()
	local remotes = ReplicatedStorage:FindFirstChild("Remotes")
	if not remotes then
		remotes = Instance.new("Folder")
		remotes.Name = "Remotes"
		remotes.Parent = ReplicatedStorage
	end
	event = Instance.new("RemoteEvent")
	event.Name = "WorkerStash"
	event.Parent = remotes
	Players.PlayerRemoving:Connect(function(p)
		away[p] = nil
	end)
end

-- Studio only: ServerStorage.WorkerStashDebug (tests): ("Rebuild", "Rosa:Raft,Mo:Mall") puts helpers back like a
-- resumed run; ("Every", seconds) makes every helper pull that often; ("State") = the first player's crate.
local function studioHook()
	local hook = Instance.new("BindableFunction")
	hook.Name = "WorkerStashDebug"
	hook.OnInvoke = function(command: string, arg: any): any
		local player = Players:GetPlayers()[1]
		local raft = player and RaftService.GetPlayRaft(player)
		if not raft then
			return "no raft"
		end
		if command == "Rebuild" then
			require(script.Parent:WaitForChild("CampService") :: any).Rebuild(raft, arg)
			return raft:GetAttribute("Missing")
		elseif command == "Every" then
			local n = tonumber(arg) or 5
			(Config :: any).HELPER_JOBS.Grab.Every = { n, n, n }
			return n
		end
		return { total = total(raft), got = gotSoFar(raft), crate = WorkerStashService.CratePos(raft) }
	end
	hook.Parent = game:GetService("ServerStorage")
end

function WorkerStashService.Start()
	if not (S and S.Enabled) then
		return
	end
	if game:GetService("RunService"):IsStudio() then
		studioHook()
	end
	local rafts = workspace:WaitForChild("Rafts")
	rafts.ChildAdded:Connect(watchRaft)
	for _, r in rafts:GetChildren() do
		watchRaft(r)
	end
	task.spawn(function()
		while true do
			task.wait(1)
			local ok, err = pcall(checkAway)
			if not ok then
				warn("WorkerStashService:", err)
			end
		end
	end)
end

return WorkerStashService
