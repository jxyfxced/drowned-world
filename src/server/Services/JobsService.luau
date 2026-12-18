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
	local pr = SaveService.GetProgress(player)
	local lastGift = if pr and typeof(pr.DailyGiftAt) == "number" then pr.DailyGiftAt else 0
	local cd = (Config.DAILY_GIFT and Config.DAILY_GIFT.CooldownSeconds) or 86400
	player:SetAttribute("DailyGiftNextAt", if lastGift > 0 then lastGift + cd else 0)
	local streak = if pr and typeof(pr.LoginStreak) == "number" then pr.LoginStreak else 0
	local grace = (Config.DAILY_GIFT and Config.DAILY_GIFT.GraceSeconds) or 172800
	if lastGift > 0 and os.time() - lastGift > grace then
		streak = 0
	end
	player:SetAttribute("LoginStreak", math.clamp(streak, 0, 7))
	player:SetAttribute("LoginTotalDays", if pr and typeof(pr.LoginTotalDays) == "number" then pr.LoginTotalDays else streak)
	player:SetAttribute("Day30GiftClaimed", pr and pr.Day30GiftClaimed == true or false)
	-- Companions & Charms attributes
	local comps = if pr and typeof(pr.Companions) == "table" then pr.Companions else {}
	for _, comp in Config.COMPANIONS do
		player:SetAttribute("Comp_" .. comp.Id, comps[comp.Id] == true)
	end
	local eqComp = if pr and typeof(pr.EquippedCompanion) == "string" and comps[pr.EquippedCompanion] then pr.EquippedCompanion else ""
	player:SetAttribute("EquippedCompanion", eqComp)
	local charms = if pr and typeof(pr.Charms) == "table" then pr.Charms else {}
	for _, ch in Config.CHARMS do
		player:SetAttribute("Charm_" .. ch.Id, math.clamp(tonumber(charms[ch.Id]) or 0, 0, 3))
	end
	local eqCharm = if pr and typeof(pr.EquippedCharm) == "string" and (tonumber(charms[pr.EquippedCharm]) or 0) >= 1 then pr.EquippedCharm else ""
	player:SetAttribute("EquippedCharm", eqCharm)
end

local function currentClassStock(): { [string]: boolean }
	local cfg = Config.CLASS_SHOP
	local slot = math.floor(os.time() / math.max(cfg.RotateSeconds, 60))
	local rng = Random.new(slot * 31337 + 9001)
	local paid = {}
	for i, c in Config.CLASSES do
		if i > Config.FREE_JOBS then
			table.insert(paid, c.Id)
		end
	end
	local out: { [string]: boolean } = {}
	for _ = 1, math.min(cfg.StockCount, #paid) do
		local idx = rng:NextInteger(1, #paid)
		local picked = table.remove(paid, idx)
		if picked then
			out[picked] = true
		end
	end
	return out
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
	local idx, job = jobIndex(id)
	local jobs = SaveService.GetJobs(player)
	if not idx or not job or not jobs then
		return
	end
	local level = JobsService.LevelOf(player, job.Id)
	if level >= #job.Levels then
		return
	end
	-- Timed Class Shop Rotation: unowned paid classes must be in the current 2-hour rotation stock
	if level == 0 and idx > Config.FREE_JOBS and not currentClassStock()[job.Id] then
		player:SetAttribute("JobBuyFail", (tonumber(player:GetAttribute("JobBuyFail")) or 0) + 1)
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

local function skipMastery(player: Player, id: any)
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
	if level < 1 or level >= #job.Levels then
		return
	end
	local skipTable = job.SkipPrice
	local price = if typeof(skipTable) == "table" then (skipTable[level + 1] or 60) else 60
	if not SaveService.SpendPearls(player, price) then
		player:SetAttribute("JobBuyFail", (tonumber(player:GetAttribute("JobBuyFail")) or 0) + 1)
		return
	end
	jobs[job.Id] = level + 1
	player:SetAttribute("Job_" .. job.Id, level + 1)
end

local function redeemCode(player: Player, raw: any)
	if player:GetAttribute("DataLoaded") ~= true or typeof(raw) ~= "string" then
		remote:FireClient(player, "CodeResult", false, "Save still loading.")
		return
	end
	local now = os.clock()
	if now - (lastBuy[player] or 0) < 0.4 then
		return
	end
	lastBuy[player] = now
	local code = string.upper((string.gsub(raw, "%s+", "")))
	local reward = (Config.CODES :: any)[code]
	if typeof(reward) ~= "number" or reward <= 0 then
		remote:FireClient(player, "CodeResult", false, "Invalid code.")
		return
	end
	local pr = SaveService.GetProgress(player)
	if not pr then
		remote:FireClient(player, "CodeResult", false, "Save not ready.")
		return
	end
	if typeof(pr.Codes) ~= "table" then
		pr.Codes = {}
	end
	if pr.Codes[code] then
		remote:FireClient(player, "CodeResult", false, "Code already used!")
		return
	end
	pr.Codes[code] = true
	SaveService.AddPearls(player, reward)
	remote:FireClient(player, "CodeResult", true, `+{reward} 💎 redeemed!`)
end

local function findCompanion(id: any): { [string]: any }?
	for _, c in Config.COMPANIONS do
		if c.Id == id then
			return c
		end
	end
	return nil
end

local function findCrate(id: any): { [string]: any }?
	for _, c in Config.COMPANION_CRATES do
		if c.Id == id then
			return c
		end
	end
	return nil
end

local function findCharm(id: any): { [string]: any }?
	for _, c in Config.CHARMS do
		if c.Id == id then
			return c
		end
	end
	return nil
end

local function currentCharmStock(): { [string]: boolean }
	local cfg = Config.CHARM_SHOP
	local slot = math.floor(os.time() / math.max(cfg.RotateSeconds, 60))
	local rng = Random.new(slot * 48271 + 1337)
	local pool = table.clone(Config.CHARMS)
	local out: { [string]: boolean } = {}
	for _ = 1, math.min(cfg.StockCount, #pool) do
		local idx = rng:NextInteger(1, #pool)
		local picked = table.remove(pool, idx)
		if picked then
			out[picked.Id] = true
		end
	end
	return out
end

local function grantCompanion(player: Player, pr: any, compId: string): boolean
	if typeof(pr.Companions) ~= "table" then
		pr.Companions = {}
	end
	local already = pr.Companions[compId] == true
	pr.Companions[compId] = true
	player:SetAttribute("Comp_" .. compId, true)
	if (player:GetAttribute("EquippedCompanion") or "") == "" then
		pr.EquippedCompanion = compId
		player:SetAttribute("EquippedCompanion", compId)
	end
	return already
end

local function openCrate(player: Player, crateId: any)
	if player:GetAttribute("InLobby") ~= true or player:GetAttribute("DataLoaded") ~= true then
		return
	end
	local now = os.clock()
	if now - (lastBuy[player] or 0) < 0.4 then
		return
	end
	lastBuy[player] = now
	local crate = findCrate(crateId)
	local pr = SaveService.GetProgress(player)
	if not crate or not pr then
		return
	end
	if not SaveService.SpendPearls(player, crate.Price) then
		remote:FireClient(player, "CrateResult", false, "Not enough 💎!")
		return
	end
	local total = 0
	for _, d in crate.Drops do
		total += d.Odds
	end
	local roll = math.random() * total
	local wonId = crate.Drops[1].Id
	local acc = 0
	for _, d in crate.Drops do
		acc += d.Odds
		if roll <= acc then
			wonId = d.Id
			break
		end
	end
	local comp = findCompanion(wonId)
	local dup = grantCompanion(player, pr, wonId)
	local msg = if comp then `{comp.Icon} Won {comp.Title}!` else `Won {wonId}!`
	if dup then
		local refund = math.floor(crate.Price * 0.4 + 0.5)
		SaveService.AddPearls(player, refund)
		msg = `{msg} (Duplicate +{refund} 💎)`
	end
	remote:FireClient(player, "CrateResult", true, msg, wonId)
end

local function equipCompanion(player: Player, compId: any)
	if player:GetAttribute("DataLoaded") ~= true or typeof(compId) ~= "string" then
		return
	end
	local pr = SaveService.GetProgress(player)
	if not pr then
		return
	end
	if compId == "" then
		pr.EquippedCompanion = ""
		player:SetAttribute("EquippedCompanion", "")
		return
	end
	local comps = if typeof(pr.Companions) == "table" then pr.Companions else {}
	if comps[compId] ~= true then
		return
	end
	pr.EquippedCompanion = compId
	player:SetAttribute("EquippedCompanion", compId)
end

local function buyCharm(player: Player, charmId: any)
	if player:GetAttribute("InLobby") ~= true or player:GetAttribute("DataLoaded") ~= true then
		return
	end
	local now = os.clock()
	if now - (lastBuy[player] or 0) < 0.4 then
		return
	end
	lastBuy[player] = now
	local ch = findCharm(charmId)
	local pr = SaveService.GetProgress(player)
	if not ch or not pr then
		return
	end
	if typeof(pr.Charms) ~= "table" then
		pr.Charms = {}
	end
	local tier = tonumber(pr.Charms[ch.Id]) or 0
	if tier >= 1 then
		remote:FireClient(player, "CharmResult", false, "Already owned! Upgrade in MY CHARMS.")
		return
	end
	local stock = currentCharmStock()
	if not stock[ch.Id] then
		remote:FireClient(player, "CharmResult", false, "Out of stock — wait for rotation!")
		return
	end
	if not SaveService.SpendPearls(player, ch.Price) then
		remote:FireClient(player, "CharmResult", false, "Not enough 💎!")
		return
	end
	pr.Charms[ch.Id] = 1
	player:SetAttribute("Charm_" .. ch.Id, 1)
	if (player:GetAttribute("EquippedCharm") or "") == "" then
		pr.EquippedCharm = ch.Id
		player:SetAttribute("EquippedCharm", ch.Id)
	end
	remote:FireClient(player, "CharmResult", true, `{ch.Icon} {ch.Title} (Tier I) bought!`)
end

local function upgradeCharm(player: Player, charmId: any)
	if player:GetAttribute("InLobby") ~= true or player:GetAttribute("DataLoaded") ~= true then
		return
	end
	local now = os.clock()
	if now - (lastBuy[player] or 0) < 0.4 then
		return
	end
	lastBuy[player] = now
	local ch = findCharm(charmId)
	local pr = SaveService.GetProgress(player)
	if not ch or not pr or typeof(pr.Charms) ~= "table" then
		return
	end
	local tier = tonumber(pr.Charms[ch.Id]) or 0
	if tier < 1 or tier >= 3 then
		return
	end
	local price = ch.UpgradePrices[tier] or 100
	if not SaveService.SpendPearls(player, price) then
		remote:FireClient(player, "CharmResult", false, "Not enough 💎!")
		return
	end
	tier += 1
	pr.Charms[ch.Id] = tier
	player:SetAttribute("Charm_" .. ch.Id, tier)
	local roman = if tier == 2 then "II" else "III"
	remote:FireClient(player, "CharmResult", true, `{ch.Icon} {ch.Title} upgraded to Tier {roman}!`)
end

local function equipCharm(player: Player, charmId: any)
	if player:GetAttribute("DataLoaded") ~= true or typeof(charmId) ~= "string" then
		return
	end
	local pr = SaveService.GetProgress(player)
	if not pr then
		return
	end
	if charmId == "" then
		pr.EquippedCharm = ""
		player:SetAttribute("EquippedCharm", "")
		return
	end
	local charms = if typeof(pr.Charms) == "table" then pr.Charms else {}
	if (tonumber(charms[charmId]) or 0) < 1 then
		return
	end
	pr.EquippedCharm = charmId
	player:SetAttribute("EquippedCharm", charmId)
end

local function claimDailyGift(player: Player)
	if player:GetAttribute("InLobby") ~= true or player:GetAttribute("DataLoaded") ~= true then
		return
	end
	local now = os.clock()
	if now - (lastBuy[player] or 0) < 0.4 then
		return
	end
	lastBuy[player] = now
	local pr = SaveService.GetProgress(player)
	if not pr then
		return
	end
	local cfg = Config.DAILY_GIFT
	local nowUnix = os.time()
	local lastAt = if typeof(pr.DailyGiftAt) == "number" then pr.DailyGiftAt else 0
	if nowUnix - lastAt < cfg.CooldownSeconds then
		player:SetAttribute("DailyGiftNextAt", lastAt + cfg.CooldownSeconds)
		remote:FireClient(player, "GiftResult", false, "Come back tomorrow!")
		return
	end
	local streak = if typeof(pr.LoginStreak) == "number" then pr.LoginStreak else 0
	if lastAt > 0 and nowUnix - lastAt > (cfg.GraceSeconds or 172800) then
		streak = 0
	end
	streak = (streak % 7) + 1
	pr.LoginStreak = streak
	local totalDays = (if typeof(pr.LoginTotalDays) == "number" then pr.LoginTotalDays else (streak - 1)) + 1
	pr.LoginTotalDays = totalDays
	pr.DailyGiftAt = nowUnix
	local rewardDef = cfg.Days[streak] or { Pearls = cfg.Reward, Desc = `+{cfg.Reward} 💎` }
	local pearls = rewardDef.Pearls or cfg.Reward
	local extraMsg = ""
	if rewardDef.Companion then
		local dup = grantCompanion(player, pr, rewardDef.Companion)
		if dup then
			pearls += 50
			extraMsg = " (+50 💎 duplicate bonus)"
		end
	end
	local day30 = (cfg :: any).Day30
	if day30 and totalDays >= 30 and pr.Day30GiftClaimed ~= true then
		pr.Day30GiftClaimed = true
		pearls += (day30.Pearls or 1000)
		if day30.Companion then
			grantCompanion(player, pr, day30.Companion)
		end
		extraMsg ..= ` + DAY 30 MEGA GIFT ({day30.Desc})!`
	end
	SaveService.AddPearls(player, pearls)
	player:SetAttribute("LoginStreak", streak)
	player:SetAttribute("LoginTotalDays", totalDays)
	player:SetAttribute("Day30GiftClaimed", pr.Day30GiftClaimed == true)
	player:SetAttribute("DailyGiftNextAt", nowUnix + cfg.CooldownSeconds)
	remote:FireClient(player, "GiftResult", true, `Present Day {streak} opened: {rewardDef.Desc}{extraMsg}!`)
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

-- Floating nameplate above each elevated 3D class showcase pedestal.
local function pedestalLabel(anchor: BasePart, job: { [string]: any }, accent: Color3)
	local bb = Instance.new("BillboardGui")
	bb.Name = "ClassTag"
	bb.Size = UDim2.new(8.5, 0, 2.7, 0)
	bb.StudsOffset = Vector3.new(0, 7.2, 0)
	bb.MaxDistance = 95
	bb.LightInfluence = 0
	bb.AlwaysOnTop = false
	bb.Parent = anchor
	local title = Instance.new("TextLabel")
	title.Name = "Title"
	title.BackgroundTransparency = 1
	title.Position = UDim2.fromScale(0, 0)
	title.Size = UDim2.fromScale(1, 0.56)
	title.TextScaled = true
	title.Font = Enum.Font.GothamBlack
	title.TextColor3 = accent
	title.Text = `{job.Icon} {job.Title}`
	title.Parent = bb
	local ts = Instance.new("UIStroke")
	ts.Thickness = 3
	ts.Color = Color3.fromRGB(16, 20, 28)
	ts.Parent = title
	local sub = Instance.new("TextLabel")
	sub.Name = "Sub"
	sub.BackgroundTransparency = 1
	sub.Position = UDim2.fromScale(0, 0.56)
	sub.Size = UDim2.fromScale(1, 0.42)
	sub.TextScaled = true
	sub.Font = Enum.Font.FredokaOne
	sub.TextColor3 = Color3.new(1, 1, 1)
	local hero = JobLook.Hero(job)
	local priceText = if job.Price[1] > 0 then `💎 {job.Price[1]}` else "FREE"
	sub.Text = if hero then `{hero.Hero} · {priceText}` else priceText
	sub.Parent = bb
	local ss = Instance.new("UIStroke")
	ss.Thickness = 2.5
	ss.Color = Color3.fromRGB(16, 20, 28)
	ss.Parent = sub
end

local function shopPart(model: Model, name: string, size: Vector3, cf: CFrame, color: Color3, material: Enum.Material?, shape: Enum.PartType?): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = material or Enum.Material.SmoothPlastic
	p.Anchored = true
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	if shape then
		p.Shape = shape
	end
	p.Parent = model
	return p
end

-- Thematic 3D prop sitting beside each class hero on its pedestal.
local function pedestalProp(model: Model, kind: string?, cf: CFrame, accent: Color3)
	if not kind then
		return
	end
	local function decoP(name: string, size: Vector3, rel: CFrame, col: Color3, mat: Enum.Material?, shape: Enum.PartType?): Part
		local p = shopPart(model, name, size, cf * rel, col, mat, shape)
		p.CanCollide = false
		p.CastShadow = false
		return p
	end
	if kind == "Crate" then
		decoP("PropCrate", Vector3.new(1.5, 1.3, 1.5), CFrame.new(0, 0.65, 0) * CFrame.Angles(0, math.rad(18), 0), Color3.fromRGB(168, 118, 72), Enum.Material.WoodPlanks)
		decoP("PropBand", Vector3.new(1.56, 0.22, 1.56), CFrame.new(0, 0.65, 0) * CFrame.Angles(0, math.rad(18), 0), accent, Enum.Material.Metal)
	elseif kind == "Tank" then
		decoP("PropTank", Vector3.new(1.7, 0.72, 0.72), CFrame.new(0, 0.85, 0) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(240, 200, 50), Enum.Material.Metal, Enum.PartType.Cylinder)
		decoP("PropValve", Vector3.new(0.32, 0.32, 0.32), CFrame.new(0, 1.75, 0), accent, Enum.Material.Neon, Enum.PartType.Ball)
	elseif kind == "Toolbox" then
		decoP("PropBox", Vector3.new(1.6, 0.9, 0.9), CFrame.new(0, 0.45, 0) * CFrame.Angles(0, math.rad(-20), 0), Color3.fromRGB(210, 68, 45), Enum.Material.Metal)
		decoP("PropHandle", Vector3.new(0.7, 0.16, 0.16), CFrame.new(0, 1.0, 0) * CFrame.Angles(0, math.rad(-20), 0), Color3.fromRGB(210, 215, 225), Enum.Material.Metal)
	elseif kind == "Medkit" then
		decoP("PropMed", Vector3.new(1.4, 0.95, 0.85), CFrame.new(0, 0.48, 0) * CFrame.Angles(0, math.rad(12), 0), Color3.fromRGB(248, 248, 250), Enum.Material.SmoothPlastic)
		decoP("PropCrossH", Vector3.new(0.65, 0.18, 0.9), CFrame.new(0, 0.5, 0) * CFrame.Angles(0, math.rad(12), 0), accent, Enum.Material.Neon)
		decoP("PropCrossV", Vector3.new(0.18, 0.65, 0.9), CFrame.new(0, 0.5, 0) * CFrame.Angles(0, math.rad(12), 0), accent, Enum.Material.Neon)
	elseif kind == "Target" then
		decoP("PropStand", Vector3.new(0.25, 1.5, 0.25), CFrame.new(0, 0.75, 0), Color3.fromRGB(130, 90, 55), Enum.Material.Wood)
		decoP("PropBull", Vector3.new(0.2, 1.4, 1.4), CFrame.new(0, 1.4, -0.15) * CFrame.Angles(0, math.rad(90), 0), Color3.fromRGB(240, 238, 232), Enum.Material.SmoothPlastic, Enum.PartType.Cylinder)
		decoP("PropCore", Vector3.new(0.24, 0.55, 0.55), CFrame.new(0, 1.4, -0.17) * CFrame.Angles(0, math.rad(90), 0), accent, Enum.Material.Neon, Enum.PartType.Cylinder)
	elseif kind == "Lantern" then
		decoP("PropBase", Vector3.new(0.9, 0.3, 0.9), CFrame.new(0, 0.15, 0), Color3.fromRGB(60, 50, 44), Enum.Material.Metal)
		decoP("PropFlame", Vector3.new(0.62, 0.95, 0.62), CFrame.new(0, 0.75, 0), accent, Enum.Material.Neon)
		decoP("PropTop", Vector3.new(1.0, 0.22, 1.0), CFrame.new(0, 1.32, 0), Color3.fromRGB(60, 50, 44), Enum.Material.Metal)
	elseif kind == "PlasmaCell" then
		decoP("PropCell", Vector3.new(1.5, 0.82, 0.82), CFrame.new(0, 0.75, 0) * CFrame.Angles(0, 0, math.rad(90)), accent, Enum.Material.Neon, Enum.PartType.Cylinder)
		decoP("PropCapT", Vector3.new(0.2, 0.96, 0.96), CFrame.new(0, 1.5, 0) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(48, 56, 68), Enum.Material.Metal, Enum.PartType.Cylinder)
		decoP("PropCapB", Vector3.new(0.2, 0.96, 0.96), CFrame.new(0, 0.1, 0) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(48, 56, 68), Enum.Material.Metal, Enum.PartType.Cylinder)
	elseif kind == "Helm" then
		decoP("PropPost", Vector3.new(0.35, 1.4, 0.35), CFrame.new(0, 0.7, 0), Color3.fromRGB(130, 88, 54), Enum.Material.Wood)
		decoP("PropWheel", Vector3.new(0.22, 1.5, 1.5), CFrame.new(0, 1.35, -0.25) * CFrame.Angles(0, math.rad(90), 0), accent, Enum.Material.Wood, Enum.PartType.Cylinder)
	end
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

-- Warm wood-paneled Sunny Bay Boathouse Showcase Booth for live 3D class previews.
local function buildBoathouseBooth(parent: Instance, floorY: number)
	if workspace:FindFirstChild("BoathouseBooth", true) then
		return
	end
	local L = Config.LOBBY
	local o = Vector3.new(L.Origin.X - 158, floorY + 2, L.Origin.Z + 135)
	local base = CFrame.new(o)
	local booth = Instance.new("Model")
	booth.Name = "BoathouseBooth"

	local plank = Color3.fromRGB(92, 62, 40)
	local darkOak = Color3.fromRGB(52, 36, 26)
	local navyBackdrop = Color3.fromRGB(24, 36, 54)
	local brass = Color3.fromRGB(218, 176, 72)
	local rope = Color3.fromRGB(186, 162, 118)

	-- Darker weathered-wood & deep navy backdrop so hats, faces, and glowing gear read crisply without washing out
	shopPart(booth, "Floor", Vector3.new(26, 1, 24), base * CFrame.new(0, -0.5, 0), plank, Enum.Material.WoodPlanks)
	shopPart(booth, "BackWall", Vector3.new(26, 15, 1), base * CFrame.new(0, 7.5, 10), navyBackdrop, Enum.Material.WoodPlanks)
	shopPart(booth, "LeftWall", Vector3.new(1, 15, 24), base * CFrame.new(-12.5, 7.5, 0), darkOak, Enum.Material.WoodPlanks)
	shopPart(booth, "RightWall", Vector3.new(1, 15, 24), base * CFrame.new(12.5, 7.5, 0), darkOak, Enum.Material.WoodPlanks)
	shopPart(booth, "Ceiling", Vector3.new(26, 1, 24), base * CFrame.new(0, 15, 0), darkOak, Enum.Material.WoodPlanks)
	for _, z in { -4, 2, 8 } do
		shopPart(booth, "Beam", Vector3.new(25, 1.1, 1.1), base * CFrame.new(0, 14.1, z), darkOak, Enum.Material.Wood)
	end
	-- Dark weathered oak wainscoting & muted brass porthole (non-neon so it never blows out behind the hero's head)
	shopPart(booth, "Wainscot", Vector3.new(25.2, 4.2, 0.3), base * CFrame.new(0, 2.1, 9.35), darkOak, Enum.Material.WoodPlanks)
	shopPart(booth, "PortholeRim", Vector3.new(0.45, 4.4, 4.4), base * CFrame.new(0, 9.2, 9.3) * CFrame.Angles(0, math.rad(90), 0), brass, Enum.Material.Metal, Enum.PartType.Cylinder)
	local glass = shopPart(booth, "PortholeGlass", Vector3.new(0.25, 3.5, 3.5), base * CFrame.new(0, 9.2, 9.25) * CFrame.Angles(0, math.rad(90), 0), Color3.fromRGB(32, 58, 84), Enum.Material.Glass, Enum.PartType.Cylinder)
	glass.Transparency = 0.25
	-- Permanent warm interior Boathouse lighting (never tagged LobbyLamp so it stays bright even at ClockTime night!)
	local ceilingLamp = shopPart(booth, "CeilingFixture", Vector3.new(9.5, 0.45, 5.5), base * CFrame.new(0, 14.3, -1.5), Color3.fromRGB(255, 240, 210), Enum.Material.Neon)
	ceilingLamp.CanCollide = false
	local sl = Instance.new("SurfaceLight")
	sl.Face = Enum.NormalId.Bottom
	sl.Color = Color3.fromRGB(255, 238, 206)
	sl.Range = 34
	sl.Brightness = 2.4
	sl.Angle = 125
	sl.Shadows = false
	sl.Parent = ceilingLamp
	local keyLamp = shopPart(booth, "KeyLight", Vector3.new(1.0, 1.0, 1.0), base * CFrame.new(-7.5, 9.2, -6.5), Color3.fromRGB(255, 236, 198), Enum.Material.Neon, Enum.PartType.Ball)
	keyLamp.CanCollide = false
	keyLamp.Transparency = 1
	local kl = Instance.new("PointLight")
	kl.Color = Color3.fromRGB(255, 240, 214)
	kl.Range = 34
	kl.Brightness = 2.8
	kl.Shadows = false
	kl.Parent = keyLamp
	local fillLamp = shopPart(booth, "FillLight", Vector3.new(0.8, 0.8, 0.8), base * CFrame.new(7.5, 6.2, -5.5), Color3.fromRGB(190, 224, 255), Enum.Material.SmoothPlastic, Enum.PartType.Ball)
	fillLamp.CanCollide = false
	fillLamp.Transparency = 1
	local fl = Instance.new("PointLight")
	fl.Color = Color3.fromRGB(196, 224, 255)
	fl.Range = 28
	fl.Brightness = 1.15
	fl.Shadows = false
	fl.Parent = fillLamp
	-- Coastal props framing the stage: dock crate, coiled rope, glass fishing floats
	shopPart(booth, "Crate", Vector3.new(2.8, 2.4, 2.8), base * CFrame.new(-7.8, 1.2, 5.5) * CFrame.Angles(0, math.rad(22), 0), plank, Enum.Material.WoodPlanks)
	shopPart(booth, "RopeCoil", Vector3.new(0.6, 2.4, 2.4), base * CFrame.new(7.4, 0.3, 5.2) * CFrame.Angles(0, 0, math.rad(90)), rope, Enum.Material.Fabric, Enum.PartType.Cylinder)
	shopPart(booth, "FloatA", Vector3.new(1.3, 1.3, 1.3), base * CFrame.new(6.8, 0.9, 6.8), Color3.fromRGB(58, 165, 158), Enum.Material.Glass, Enum.PartType.Ball)
	shopPart(booth, "FloatB", Vector3.new(1.0, 1.0, 1.0), base * CFrame.new(-6.2, 2.9, 5.4), Color3.fromRGB(198, 128, 66), Enum.Material.Glass, Enum.PartType.Ball)

	-- Elevated round oak & brass central showcase stage
	shopPart(booth, "StageBase", Vector3.new(0.9, 7.6, 7.6), base * CFrame.new(0, 0.45, 2) * CFrame.Angles(0, 0, math.rad(90)), darkOak, Enum.Material.WoodPlanks, Enum.PartType.Cylinder)
	local stageTop = shopPart(booth, "StageCenter", Vector3.new(0.45, 6.6, 6.6), base * CFrame.new(0, 1.1, 2) * CFrame.Angles(0, 0, math.rad(90)), brass, Enum.Material.Metal, Enum.PartType.Cylinder)
	stageTop:SetAttribute("StageFeetCF", base * CFrame.new(0, 1.35, 2))
	local camAnchor = shopPart(booth, "CameraAnchor", Vector3.new(0.5, 0.5, 0.5), CFrame.lookAt(base.Position + Vector3.new(0, 4.9, -9.2), base.Position + Vector3.new(0, 4.1, 2)), Color3.new(1, 1, 1))
	camAnchor.Transparency = 1
	camAnchor.CanCollide = false

	booth.PrimaryPart = stageTop
	CollectionService:AddTag(booth, "ClassShowcaseBooth")
	booth.Parent = parent
end

-- Open sunlit Sunny Bay Marina 8-Class Showcase Pavilion: curved semi-circle of elevated 3D pedestals
-- on weathered wood decking with coastal rope/post railings BEHIND the pedestals so walking up is unobstructed.
local function buildShop(booth: BasePart)
	if workspace:FindFirstChild("JobsShop", true) then
		return
	end
	local C = Config.JOBS_SHOP
	local L = Config.LOBBY
	local floorY = booth.Position.Y - booth.Size.Y / 2
	buildBoathouseBooth(booth.Parent :: Instance, floorY)
	local center = Vector3.new(L.Origin.X + C.Offset.X, floorY, L.Origin.Z + L.SpawnZ + C.Offset.Z)
	local radius: number = C.ArcRadius or 28
	local arcDeg: number = C.ArcDegrees or 132
	local pedH: number = C.PedestalHeight or 2.2

	local model = Instance.new("Model")
	model.Name = "JobsShop"

	local plankColor = Color3.fromRGB(188, 134, 86)
	local weathered = Color3.fromRGB(142, 102, 68)
	local ropeColor = Color3.fromRGB(214, 188, 138)
	local stoneColor = Color3.fromRGB(228, 224, 214)

	-- Open weathered-wood boardwalk deck curving under the semi-circle (zero walls, zero glass box)
	local deck = shopPart(model, "PavilionDeck", Vector3.new(0.45, radius * 2 + 14, radius * 2 + 14), CFrame.new(center + Vector3.new(0, 0.2, 4)) * CFrame.Angles(0, 0, math.rad(90)), plankColor, Enum.Material.WoodPlanks, Enum.PartType.Cylinder)
	deck.CastShadow = false

	-- Coastal timber posts + nautical rope railing placed cleanly BEHIND the 8 pedestals (unobstructed front access)
	local railPosts = 9
	local postPositions: { Vector3 } = {}
	for i = 0, railPosts do
		local frac = i / railPosts
		local ang = math.rad(-arcDeg * 0.56 + frac * arcDeg * 1.12)
		local rOut = radius + 7.5
		local pos = center + Vector3.new(math.sin(ang) * rOut, 0, math.cos(ang) * rOut)
		table.insert(postPositions, pos)
		shopPart(model, "ArcPost", Vector3.new(0.85, 4.4, 0.85), CFrame.new(pos + Vector3.new(0, 2.2, 0)), weathered, Enum.Material.Wood)
		if i == 0 or i == railPosts or i == math.floor(railPosts / 2) then
			shopPart(model, "LanternPost", Vector3.new(0.7, 9.2, 0.7), CFrame.new(pos + Vector3.new(0, 4.6, 0)), weathered, Enum.Material.Wood)
			local cap = shopPart(model, "LanternCap", Vector3.new(1.6, 0.35, 1.6), CFrame.new(pos + Vector3.new(0, 9.9, 0)), Color3.fromRGB(46, 56, 68), Enum.Material.Metal)
			cap.CanCollide = false
			local glow = shopPart(model, "LanternGlow", Vector3.new(1.1, 1.35, 1.1), CFrame.new(pos + Vector3.new(0, 9.1, 0)), Color3.fromRGB(255, 224, 150), Enum.Material.Neon)
			glow.CanCollide = false
			glow.CastShadow = false
			local pl = Instance.new("PointLight")
			pl.Color = Color3.fromRGB(255, 210, 135)
			pl.Range = 22
			pl.Brightness = 1.15
			pl.Shadows = false
			pl.Parent = glow
			CollectionService:AddTag(glow, "LobbyLamp")
		end
	end
	for i = 1, #postPositions - 1 do
		local a, b = postPositions[i], postPositions[i + 1]
		local len = (b - a).Magnitude
		local mid = (a + b) / 2
		for _, h in { 3.5, 2.1 } do
			local rPart = shopPart(model, "ArcRope", Vector3.new(0.24, 0.24, len), CFrame.lookAt(mid + Vector3.new(0, h, 0), b + Vector3.new(0, h, 0)), ropeColor, Enum.Material.Fabric)
			rPart.CanCollide = false
			rPart.CastShadow = false
		end
	end

	-- 8 Elevated 3D Class Showcase Pedestals arrayed along the sunlit semi-circle (top/featured classes), facing the spawn & sea
	local featured: { { [string]: any } } = {}
	for _, job in Config.CLASSES do
		if job.Featured then
			table.insert(featured, job)
		end
	end
	if #featured == 0 then
		for i = 1, math.min(8, #Config.CLASSES) do
			table.insert(featured, Config.CLASSES[i])
		end
	end
	local n = #featured
	local lookTarget = Vector3.new(center.X, floorY, L.Origin.Z + L.SpawnZ - 8)
	for i, job in featured do
		local frac = if n > 1 then (i - 1) / (n - 1) else 0.5
		local ang = math.rad(-arcDeg / 2 + frac * arcDeg)
		local pPos = center + Vector3.new(math.sin(ang) * radius, 0, math.cos(ang) * radius)
		local faceCF = CFrame.lookAt(pPos, Vector3.new(lookTarget.X, pPos.Y, lookTarget.Z))
		local accent: Color3 = job.Accent or Color3.fromRGB(110, 215, 255)

		shopPart(model, "Step_" .. job.Id, Vector3.new(0.9, 8.2, 8.2), CFrame.new(pPos + Vector3.new(0, 0.45, 0)) * CFrame.Angles(0, 0, math.rad(90)), weathered, Enum.Material.WoodPlanks, Enum.PartType.Cylinder)
		local podium = shopPart(model, "Stand_" .. job.Id, Vector3.new(pedH - 0.5, 6.4, 6.4), CFrame.new(pPos + Vector3.new(0, 0.9 + (pedH - 0.5) / 2, 0)) * CFrame.Angles(0, 0, math.rad(90)), stoneColor, Enum.Material.Marble, Enum.PartType.Cylinder)
		local ring = shopPart(model, "Ring_" .. job.Id, Vector3.new(0.28, 6.8, 6.8), CFrame.new(pPos + Vector3.new(0, pedH + 0.35, 0)) * CFrame.Angles(0, 0, math.rad(90)), accent, Enum.Material.Neon, Enum.PartType.Cylinder)
		ring.CanCollide = false
		ring.CastShadow = false
		local uplight = Instance.new("PointLight")
		uplight.Color = accent
		uplight.Range = 11
		uplight.Brightness = 0.75
		uplight.Shadows = false
		uplight.Parent = ring

		-- Stylized blocky hero rig standing on top of the pedestal with animated idle pose
		local feet = faceCF * CFrame.new(0, pedH + 0.42, 0)
		local m = JobLook.Build(job, feet)
		m:SetAttribute("PedestalFeetCF", feet)
		CollectionService:AddTag(m, "LobbyHeroRig")
		m.Parent = model

		pedestalProp(model, job.Prop, feet * CFrame.new(2.0, 0, -0.45), accent)

		pedestalLabel(podium, job, accent)
		podium:SetAttribute("JobId", job.Id)
		CollectionService:AddTag(podium, "JobMannequin")
		local prompt = Instance.new("ProximityPrompt")
		prompt.ActionText = "Inspect / Pick"
		local hero = JobLook.Hero(job)
		prompt.ObjectText = if hero then `{job.Icon} {job.Title} · {hero.Hero}` else `{job.Icon} {job.Title}`
		prompt.HoldDuration = 0
		prompt.MaxActivationDistance = C.PromptReach
		prompt.RequiresLineOfSight = false
		prompt.Parent = podium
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
		elseif action == "SkipMastery" then
			skipMastery(player, id)
		elseif action == "RedeemCode" then
			redeemCode(player, id)
		elseif action == "ClaimDailyGift" then
			claimDailyGift(player)
		elseif action == "OpenCrate" then
			openCrate(player, id)
		elseif action == "EquipCompanion" then
			equipCompanion(player, id)
		elseif action == "BuyCharm" then
			buyCharm(player, id)
		elseif action == "UpgradeCharm" then
			upgradeCharm(player, id)
		elseif action == "EquipCharm" then
			equipCharm(player, id)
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
	CollectionService:GetInstanceAddedSignal("LobbyJobs"):Connect(function(booth)
		if booth:IsA("BasePart") then
			buildShop(booth)
		end
	end)
end

return JobsService
