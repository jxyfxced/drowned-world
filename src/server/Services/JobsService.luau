--!strict
-- JobsService: the crew jobs shop (Config.CLASSES; brother A 2026-12-09 "many more jobs, each a character, 3 levels,
-- a Jobs shop with mannequins"). B-AI.
-- * Remotes.Jobs: client -> server FireServer("Buy", jobId) = buy the job's next level for Tickets (Pearls).
--   The server checks: on the Dock, a real job, not max level, enough Tickets, cooldown. A new job is also picked.
-- * Player attributes "Job_<Id>" = level owned (0 = not owned; the first Config.FREE_JOBS are 1 for free).
-- * When the boat leaves the Dock (InLobby -> false): the picked job's level gives its Starter items and its
--   HealthBonus (also after each respawn in the run).
-- * The picked class hero's look (CLASS_HEROES Gear: hat, face bit, cape, scarf, back tool; JobLook.Dress) is worn on
--   the player's own avatar from the moment the class is picked, on the Dock and at sea (Config.JOB_OUTFIT).
-- * Builds the Jobs shop on the Dock: the jobs stand in its windows as mannequins with their price (tag
--   "JobMannequin", attribute JobId; LobbyHud opens the picker on that job).
-- Public: JobsService.Owns(player, id): boolean, JobsService.LevelOf(player, id): number.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local LookRetry = require(Shared:WaitForChild("LookRetry"))
local JobLook = require(Shared:WaitForChild("JobLook"))
local SaveService = require(script.Parent:WaitForChild("SaveService")) :: any

local JobsService = {}

local remote: RemoteEvent
local lastBuy: { [Player]: number } = {}

local function jobIndex(id: any): (number?, { [string]: any }?)
	for i, c in Config.CLASSES do
		if c.Id == id then
			return i, c
		end
	end
	return nil, nil
end

function JobsService.LevelOf(player: Player, id: string): number
	return tonumber(player:GetAttribute("Job_" .. id)) or 0
end

function JobsService.Owns(player: Player, id: string): boolean
	return JobsService.LevelOf(player, id) >= 1
end

-- Saved levels -> attributes (free jobs at least 1, every level clamped to the job's level count).
local function loadJobs(player: Player)
	local saved = SaveService.GetJobs(player) or {}
	for i, c in Config.CLASSES do
		local level = math.clamp(saved[c.Id] or 0, 0, #c.Levels)
		if i <= Config.FREE_JOBS then
			level = math.max(level, 1)
		end
		player:SetAttribute("Job_" .. c.Id, level)
	end
	if not JobsService.Owns(player, player:GetAttribute("Class") :: any) then
		SaveService.SetClass(player, Config.CLASS_DEFAULT)
	end
end

local function buy(player: Player, id: any)
	if player:GetAttribute("InLobby") ~= true or player:GetAttribute("DataLoaded") ~= true then
		return
	end
	local now = os.clock()
	if now - (lastBuy[player] or 0) < Config.JOB_BUY_COOLDOWN then
		return
	end
	lastBuy[player] = now
	local _, job = jobIndex(id)
	local jobs = SaveService.GetJobs(player)
	if not job or not jobs then
		return
	end
	local level = JobsService.LevelOf(player, job.Id)
	if level >= #job.Levels then
		return
	end
	local quest = JobLook.Quest(job.Id, level + 1) -- levels 2 and 3 also need the class's quest (Config.CLASS_QUESTS)
	if quest then
		local have = if quest.Stat == "BestDay" then tonumber(player:GetAttribute("BestDay")) or 0 else 0
		if quest.Stat ~= "BestDay" then
			local pr = SaveService.GetProgress(player)
			have = if pr and pr.Stats then pr.Stats[quest.Stat] or 0 else 0
		end
		if have < quest.Goal then
			player:SetAttribute("JobQuestFail", (tonumber(player:GetAttribute("JobQuestFail")) or 0) + 1)
			return
		end
	end
	local price = job.Price[level + 1] or 0
	if not SaveService.SpendPearls(player, price) then
		player:SetAttribute("JobBuyFail", (tonumber(player:GetAttribute("JobBuyFail")) or 0) + 1) -- client: "Not enough"
		return
	end
	jobs[job.Id] = level + 1
	player:SetAttribute("Job_" .. job.Id, level + 1)
	if level == 0 then
		SaveService.SetClass(player, job.Id)
	end
end

-- The run perks of the picked job (GearService.ClassOf already applies the multipliers).
local function levelPerks(player: Player): { [string]: any }?
	local i, job = jobIndex(player:GetAttribute("Class"))
	if not i or not job then
		return nil
	end
	local level = math.clamp(JobsService.LevelOf(player, job.Id), 1, #job.Levels)
	return job.Levels[level]
end

-- Class look (Config.JOB_OUTFIT, CLASS_HEROES Gear): the picked class hero's pieces (hat, face bit, cape, scarf, tool on
-- the back) on the player's own avatar, from the moment the class is picked. Never their clothes, colours or hair: only
-- an accessory in the same spot as a class piece waits in ServerStorage (a hat under the class hat, a back item under
-- the cape) and comes back when the look comes off.
local stashes: { [Player]: Folder } = {}

local function undress(player: Player)
	local character = player.Character
	local stash = stashes[player]
	stashes[player] = nil
	if not character then
		if stash then
			stash:Destroy()
		end
		return
	end
	local outfit = character:FindFirstChild("JobOutfit")
	if outfit then
		outfit:Destroy()
	end
	character:SetAttribute("JobOutfit", nil)
	if stash then
		for _, item in stash:GetChildren() do
			item.Parent = character
		end
		stash:Destroy()
	end
end

local function dress(player: Player)
	local C = Config.JOB_OUTFIT
	local character = player.Character
	local _, job = jobIndex(player:GetAttribute("Class"))
	if not C.Enabled or not character or not job then
		return
	end
	local gear = JobLook.Gear(job)
	-- already dressed for this class: only put away accessories that arrived late (appearance loads after spawn)
	local same = character:FindFirstChild("JobOutfit") ~= nil and character:GetAttribute("JobOutfit") == job.Id
	if not same then
		undress(player)
	end
	local stash = stashes[player]
	if not stash then
		stash = Instance.new("Folder")
		stash.Name = `JobStash_{player.UserId}`
		stash.Parent = game:GetService("ServerStorage")
		stashes[player] = stash
	end
	for _, item in character:GetChildren() do
		if item:IsA("Accessory") then
			local kind = item.AccessoryType.Name
			if (gear.Hat and C.Hats ~= false and table.find(C.HideForHat, kind)) or (gear.Cape and table.find(C.HideForCape, kind)) then
				item.Parent = stash
			end
		end
	end
	if same then
		return
	end
	JobLook.Dress(job, character)
	character:SetAttribute("JobOutfit", job.Id)
end
local function applyHealth(player: Player)
	local perks = levelPerks(player)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not humanoid then
		return
	end
	local bonus = if perks and player:GetAttribute("InLobby") ~= true then perks.HealthBonus or 0 else 0
	local max = Config.MAX_HEALTH + bonus
	if humanoid.MaxHealth ~= max then
		local full = humanoid.Health >= humanoid.MaxHealth
		humanoid.MaxHealth = max
		if full then
			humanoid.Health = max
		end
	end
end

local function giveStarter(player: Player)
	local perks = levelPerks(player)
	if not perks or not perks.Starter then
		return
	end
	local InventoryService = require(script.Parent:WaitForChild("InventoryService")) :: any
	for item, n in perks.Starter do
		InventoryService.Add(player, item, n)
	end
end

local function onPlayer(player: Player)
	if player:GetAttribute("DataLoaded") == true then
		loadJobs(player)
	end
	player:GetAttributeChangedSignal("DataLoaded"):Connect(function()
		if player:GetAttribute("DataLoaded") == true then
			loadJobs(player)
		end
	end)
	local wasInLobby = player:GetAttribute("InLobby") == true
	player:GetAttributeChangedSignal("InLobby"):Connect(function()
		local inLobby = player:GetAttribute("InLobby") == true
		if wasInLobby and not inLobby then
			giveStarter(player)
		end
		wasInLobby = inLobby
		applyHealth(player)
	end)
	player.CharacterAdded:Connect(function()
		local old = stashes[player]
		stashes[player] = nil
		if old then
			old:Destroy() -- the old body's put-away accessories; the new body comes with its own
		end
		task.defer(applyHealth, player)
		task.delay(1, dress, player) -- in case the appearance had loaded already
	end)
	-- dress again once the avatar's accessories have arrived (a late hat goes under the class hat)
	player.CharacterAppearanceLoaded:Connect(function()
		dress(player)
	end)
	player:GetAttributeChangedSignal("Class"):Connect(function()
		undress(player)
		dress(player)
	end)
	if player.Character then
		applyHealth(player)
	end
end

-- The Jobs shop: a shop front behind the Crew Jobs booth, the jobs in its windows on two steps.
local function plaque(parent: BasePart, job: { [string]: any })
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Front
	gui.PixelsPerStud = 40
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.Parent = parent
	local t = Instance.new("TextLabel")
	t.Name = "Text"
	t.BackgroundTransparency = 1
	t.Size = UDim2.fromScale(1, 1)
	t.TextScaled = true
	t.Font = Enum.Font.FredokaOne
	t.TextColor3 = Color3.new(1, 1, 1)
	t.TextStrokeTransparency = 0.3
	local hero = JobLook.Hero(job)
	t.Text = `{if hero then hero.Hero else job.Title}\n{if job.Price[1] > 0 then "💎 " .. job.Price[1] else "FREE"}`
	t.Parent = gui
end

local function shopPart(model: Model, name: string, size: Vector3, cf: CFrame, color: Color3, material: Enum.Material?): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = material or Enum.Material.SmoothPlastic
	p.Anchored = true
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = model
	return p
end

-- The class characters (Shared.Rigs.ClassRigs, Studio AI avatars): built once from their mesh data into
-- ReplicatedStorage.ClassModels so the shop mannequins and the Classes picker (JobLook.Build) use them; the block
-- figure stays where one is missing. Each class's meshes load side by side; a class whose mesh fails is skipped.
local function buildAvatar(id: string, parts: { any }): Model?
	local AssetService = game:GetService("AssetService")
	local model = Instance.new("Model")
	model.Name = id
	local left, failed = #parts, false
	for _, def in parts do
		task.spawn(function()
			local ok, mp = pcall(function()
				return AssetService:CreateMeshPartAsync(Content.fromUri("rbxassetid://" .. def.M), { CollisionFidelity = Enum.CollisionFidelity.Box })
			end)
			if ok and mp then
				local part = mp :: MeshPart
				part.Name = def.N
				part.Size = def.S
				part.CFrame = def.C
				part.TextureContent = Content.fromUri("rbxassetid://" .. def.T)
				part.Anchored = true
				part.CanCollide, part.CanTouch = false, false
				part.Parent = model
			else
				failed = true
				warn("[JobsService] class avatar mesh failed:", id, def.N, mp)
			end
			left -= 1
		end)
	end
	while left > 0 do
		task.wait()
	end
	if failed then
		model:Destroy()
		return nil
	end
	model.WorldPivot = CFrame.new()
	return model
end

local swapShop: (Instance, string?) -> ()

local function loadAvatars()
	local rigs = require(Shared:WaitForChild("Rigs"):WaitForChild("ClassRigs")) :: any
	if next(rigs) == nil then
		return
	end
	local folder = Instance.new("Folder")
	folder.Name = "ClassModels"
	local left = 0
	for jobId, parts in rigs do
		left += 1
		task.spawn(function()
			local body = buildAvatar(jobId, parts)
			if body then
				body.Parent = folder
			else
				-- a mesh that failed (a new asset can still be processing) is tried again later; block figure until then
				local function again()
					local b = buildAvatar(jobId, parts)
					if b then
						b.Parent = folder
						if folder.Parent then
							swapShop(folder, jobId)
						end
					else
						LookRetry.Later("Class" .. jobId, again)
					end
				end
				LookRetry.Later("Class" .. jobId, again)
			end
			left -= 1
		end)
	end
	while left > 0 do
		task.wait()
	end
	folder.Parent = ReplicatedStorage
	swapShop(folder)
end

-- swap the block mannequins already standing in the shop (only: just that class, after a late load)
function swapShop(folder: Instance, only: string?)
	local shop = workspace:FindFirstChild("JobsShop", true)
	if shop then
		for _, job in Config.CLASSES do
			if only and job.Id ~= only then
				continue
			end
			local old = shop:FindFirstChild(job.Id)
			if old and old:IsA("Model") and folder:FindFirstChild(job.Id) then
				local feet = old:GetPivot() * CFrame.new(0, -3, 0) -- the block figure's pivot is its torso, 3 up
				local new = JobLook.Build(job, feet)
				JobLook.Dress(job, new, true) -- the class hero's hat / cape (the tool is in its hand)
				old:Destroy()
				new.Parent = shop
			end
		end
	end
end

local function buildShop(booth: BasePart)
	if workspace:FindFirstChild("JobsShop", true) then
		return
	end
	local C = Config.JOBS_SHOP
	local floorY = booth.Position.Y - booth.Size.Y / 2
	-- Shop centre: C.Offset from the booth (x along the plaza, z toward the back); mannequins face -z (the spawn).
	local o = booth.Position + C.Offset
	local base = CFrame.new(o.X, floorY, o.Z)
	local model = Instance.new("Model")
	model.Name = "JobsShop"
	local half = math.ceil(#Config.CLASSES / 2)
	local width = half * C.Spacing + 4
	local wood = Color3.fromRGB(240, 235, 220)
	shopPart(model, "Floor", Vector3.new(width, 1, 16), base * CFrame.new(0, 0.5, 0), Color3.fromRGB(200, 170, 130), Enum.Material.WoodPlanks)
	shopPart(model, "Step", Vector3.new(width, 4, 7), base * CFrame.new(0, 3, 4), Color3.fromRGB(180, 150, 115), Enum.Material.WoodPlanks)
	-- brother A 2026-12-14 ("delete the whole sign and make the stand look better"): no sign, real materials (painted
	-- plank walls, a wood roof, a stone sill) and warm lamps along the ceiling so the mannequins read at dusk too.
	shopPart(model, "Back", Vector3.new(width, 18, 1), base * CFrame.new(0, 9, 8), Color3.fromRGB(120, 200, 215), Enum.Material.WoodPlanks)
	shopPart(model, "Roof", Vector3.new(width + 2, 1, 18), base * CFrame.new(0, 18, 0), Color3.fromRGB(200, 110, 60), Enum.Material.Wood)
	shopPart(model, "LeftWall", Vector3.new(1, 18, 16), base * CFrame.new(-width / 2, 9, 0), wood, Enum.Material.WoodPlanks)
	shopPart(model, "RightWall", Vector3.new(1, 18, 16), base * CFrame.new(width / 2, 9, 0), wood, Enum.Material.WoodPlanks)
	shopPart(model, "Sill", Vector3.new(width, 2, 1), base * CFrame.new(0, 1, -8), Color3.fromRGB(205, 200, 190), Enum.Material.Limestone)
	shopPart(model, "Beam", Vector3.new(width, 1, 1), base * CFrame.new(0, 17, -7.6), Color3.fromRGB(140, 95, 60), Enum.Material.Wood)
	-- not Glass material: it hides the price plaques (SurfaceGuis) behind it
	local glass = shopPart(model, "Window", Vector3.new(width, 12, 0.3), base * CFrame.new(0, 8, -8), Color3.fromRGB(190, 230, 255))
	glass.Transparency = 0.85
	glass.CanCollide = true
	for k = -1, 1 do
		local lamp = shopPart(model, "Lamp", Vector3.new(1.4, 0.4, 1.4), base * CFrame.new(k * width / 3, 17.3, 0), Color3.fromRGB(255, 225, 170), Enum.Material.Neon)
		lamp.CanCollide = false
		lamp.CastShadow = false
		local l = Instance.new("PointLight")
		l.Color = Color3.fromRGB(255, 215, 160)
		l.Range = 16
		l.Brightness = 1.2
		l.Shadows = false
		l.Parent = lamp
	end
	for i, job in Config.CLASSES do
		local row = if i <= half then 0 else 1 -- front row low, back row on the step
		local col = (i - 1) % half
		local x = (col - (half - 1) / 2) * C.Spacing + (if row == 1 then C.Spacing / 2 else 0)
		local feet = base * CFrame.new(math.clamp(x, -width / 2 + 2, width / 2 - 2), if row == 1 then 5 else 1, if row == 1 then 4 else -3)
		-- feet face -z (toward the plaza), like the booth
		local m = JobLook.Build(job, feet)
		JobLook.Dress(job, m, true)
		m.Parent = model
		local stand = shopPart(model, "Stand_" .. job.Id, Vector3.new(6, 1.8, 0.4), feet * CFrame.new(0, 0.9, -1.4), Color3.fromRGB(40, 70, 110))
		plaque(stand, job)
		stand:SetAttribute("JobId", job.Id)
		CollectionService:AddTag(stand, "JobMannequin")
		local prompt = Instance.new("ProximityPrompt")
		prompt.ActionText = "See job"
		local hero = JobLook.Hero(job)
		prompt.ObjectText = if hero then `{hero.Hero} · {job.Title}` else job.Title
		prompt.HoldDuration = 0
		prompt.MaxActivationDistance = C.PromptReach
		prompt.RequiresLineOfSight = false
		prompt.Parent = stand
	end
	model.Parent = booth.Parent
end

function JobsService.Init()
	local remotes = ReplicatedStorage:FindFirstChild("Remotes")
	if not remotes then
		local f = Instance.new("Folder")
		f.Name = "Remotes"
		f.Parent = ReplicatedStorage
		remotes = f
	end
	remote = Instance.new("RemoteEvent")
	remote.Name = "Jobs"
	remote.Parent = remotes
end

function JobsService.Start()
	remote.OnServerEvent:Connect(function(player: Player, action: any, id: any)
		if action == "Buy" then
			buy(player, id)
		end
	end)
	Players.PlayerAdded:Connect(onPlayer)
	for _, p in Players:GetPlayers() do
		task.spawn(onPlayer, p)
	end
	Players.PlayerRemoving:Connect(function(p)
		lastBuy[p] = nil
		local stash = stashes[p]
		stashes[p] = nil
		if stash then
			stash:Destroy()
		end
	end)
	for _, booth in CollectionService:GetTagged("LobbyJobs") do
		if booth:IsA("BasePart") then
			buildShop(booth)
		end
	end
	task.spawn(loadAvatars)
	CollectionService:GetInstanceAddedSignal("LobbyJobs"):Connect(function(booth)
		if booth:IsA("BasePart") then
			buildShop(booth)
		end
	end)
end

return JobsService
