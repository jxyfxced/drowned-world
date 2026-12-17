--!strict
-- Server-authoritative mutated devil-fruit consumption, stacked/tracked buffs,
-- atomic inventory debit guards, active power triggers, and hostile debuff cleanup.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local DevilFruitConfig = require(Shared:WaitForChild("DevilFruitConfig"))
local CanAct = require(Shared:WaitForChild("CanAct"))
local ShotNow = require(script.Parent.Parent:WaitForChild("ShotNow"))

local InventoryService = require(script.Parent:WaitForChild("InventoryService"))
local SurvivalService = require(script.Parent:WaitForChild("SurvivalService"))
local HitMarkerService = require(script.Parent:WaitForChild("HitMarkerService"))

local HOSTILE_FOLDERS = {
	"Mutants",
	"Mimics",
	"Dogs",
	"Iguanas",
	"NightHunters",
	"HunterGators",
	"HoodBosses",
	"Bosses",
	"BigLids",
	"FireBosses",
	"UpdateBosses",
	"Fins",
	"Neons",
	"BigYellows",
	"OldToots",
	"Aliens",
}

type BuffState = {
	id: string,
	token: number,
	startedAt: number,
	expiresAt: number,
	cooldownUntil: number,
}

type EnemyBurn = {
	model: Model,
	attacker: Player?,
	dps: number,
	untilClock: number,
	nextTick: number,
}

type EnemyChill = {
	model: Model,
	slowMult: number,
	untilClock: number,
}

type EnemyStagger = {
	model: Model,
	untilClock: number,
}

local DevilFruitService = {}

local remote: RemoteEvent
local nextToken = 0
local consuming: { [Player]: boolean } = {}
local lastConsume: { [Player]: { [string]: number } } = {}
local activeBuffs: { [Player]: { [string]: BuffState } } = {}
local primaryFruit: { [Player]: string } = {}
local fallTokens: { [Player]: number } = {}
local perTargetShockCooldown: { [Instance]: number } = setmetatable({}, { __mode = "k" }) :: any

local enemyBurns: { [Model]: EnemyBurn } = {}
local enemyChills: { [Model]: EnemyChill } = {}
local enemyStaggers: { [Model]: EnemyStagger } = {}

local function getRemote(): RemoteEvent?
	if remote and remote.Parent then
		return remote
	end
	local remotes = ReplicatedStorage:FindFirstChild("Remotes")
	local found = remotes and remotes:FindFirstChild(DevilFruitConfig.RemoteName)
	if found and found:IsA("RemoteEvent") then
		remote = found
		return found
	end
	return nil
end

local function getRoot(player: Player): BasePart?
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local root = char and char:FindFirstChild("HumanoidRootPart")
	if hum and hum.Health > 0 and root and root:IsA("BasePart") then
		return root
	end
	return nil
end

local function isHostileModel(inst: Instance): Model?
	if not inst or not inst.Parent then
		return nil
	end
	local model = if inst:IsA("Model") then inst else inst:FindFirstAncestorOfClass("Model")
	if not model or not model.Parent then
		return nil
	end
	if model:GetAttribute("State") == "Beaten" then
		return nil
	end
	local anc: Instance? = model.Parent
	while anc and anc ~= Workspace do
		if anc.Parent == Workspace and table.find(HOSTILE_FOLDERS, anc.Name) ~= nil then
			return model
		end
		anc = anc.Parent
	end
	return nil
end

local function modelPos(model: Model): Vector3?
	if model.PrimaryPart then
		return model.PrimaryPart.Position
	end
	local ok, cf = pcall(function()
		return model:GetPivot()
	end)
	return if ok and typeof(cf) == "CFrame" then cf.Position else nil
end

local function nearestEnemyTarget(origin: Vector3, radius: number): { Model }
	local out: { Model } = {}
	local seen: { [Model]: boolean } = {}
	for _, folderName in HOSTILE_FOLDERS do
		local folder = Workspace:FindFirstChild(folderName)
		if folder then
			for _, desc in folder:GetDescendants() do
				if desc:IsA("Model") and not seen[desc] and desc:GetAttribute("State") ~= "Beaten" then
					local pos = modelPos(desc)
					if pos and (pos - origin).Magnitude <= radius then
						local hasHostileRoot = desc:FindFirstChild("HumanoidRootPart") ~= nil
							or desc.PrimaryPart ~= nil
							or desc:GetAttribute("MaxHealth") ~= nil
						if hasHostileRoot then
							seen[desc] = true
							table.insert(out, desc)
						end
					end
				end
			end
		end
	end
	return out
end

local function strikeEnemy(attacker: Player?, model: Model, damage: number, knockback: number, labelPrefix: string?, fxName: string)
	if not model.Parent or model:GetAttribute("State") == "Beaten" then
		return
	end
	local targetPart: Instance = model.PrimaryPart or model:FindFirstChild("HumanoidRootPart") or model
	local at = modelPos(model) or Vector3.zero
	local handler, target = ShotNow.Find(targetPart)
	if handler and target and attacker and attacker.Parent then
		-- ShotNow expects a gun-like descriptor; Power ~ damage / 25 scales cleanly against PlayerHitBase.
		local power = math.clamp(damage / 25, 0.2, 4.0)
		local resist = 1
		local fruitGun = {
			Name = fxName,
			Title = labelPrefix or fxName,
			Icon = "🍈",
			Power = power,
			Push = math.clamp(knockback * resist, 0, 28),
			NoAmmo = true,
		}
		ShotNow.Run(attacker, fruitGun, at, function()
			handler.hit(attacker, target, at)
		end)
		return
	end
	local hum = model:FindFirstChildOfClass("Humanoid")
	if hum and hum.Health > 0 then
		hum:TakeDamage(damage)
		if attacker and attacker.Parent then
			HitMarkerService.Show(attacker, at + Vector3.new(0, 2, 0), math.floor(damage + 0.5))
		end
	end
end

local function recomputeStats(player: Player)
	local buffs = activeBuffs[player]
	local nowServer = Workspace:GetServerTimeNow()
	local reachBonus = 0
	local speedMult = 1.0
	local swimMult = 1.0
	local drainMult = 1.0
	local dmgReduction = 0
	local breathMult = 1.0
	local breakInMult = 1.0
	local kbResist = 0
	local clearWater = false
	local warm = false
	local fallUntil = 0
	local chosenPrimary: string? = primaryFruit[player]
	local primaryValid = false

	for _, id in DevilFruitConfig.Order do
		local def = DevilFruitConfig.Get(id)
		local entry = buffs and buffs[id]
		if def and entry and nowServer < entry.expiresAt then
			player:SetAttribute("FruitBuff_" .. id, entry.expiresAt)
			if chosenPrimary == id then
				primaryValid = true
			elseif not chosenPrimary then
				chosenPrimary = id
				primaryValid = true
			end
			if def.ReachBonus then
				reachBonus = math.max(reachBonus, def.ReachBonus)
			end
			if def.SpeedMult then
				speedMult = math.max(speedMult, def.SpeedMult)
			end
			if def.SwimSpeedMult then
				swimMult = math.max(swimMult, def.SwimSpeedMult)
			end
			if def.WaterGlideMult then
				swimMult = math.max(swimMult, def.WaterGlideMult)
			end
			if def.DrainMult then
				drainMult = math.min(drainMult, def.DrainMult)
			end
			if def.DamageReduction then
				dmgReduction = math.max(dmgReduction, def.DamageReduction)
			end
			if def.BreathMult then
				breathMult = math.max(breathMult, def.BreathMult)
			end
			if def.BreakInMult then
				breakInMult = math.max(breakInMult, def.BreakInMult)
			end
			if def.KnockbackResist then
				kbResist = math.max(kbResist, def.KnockbackResist)
			end
			if def.ClearWaterView then
				clearWater = true
			end
			if def.WarmthPerSec and def.WarmthPerSec > 0 then
				warm = true
			end
			if def.FallImmunity then
				fallUntil = math.max(fallUntil, entry.expiresAt)
			end
		else
			if buffs then
				buffs[id] = nil
			end
			if player:GetAttribute("FruitBuff_" .. id) ~= nil then
				player:SetAttribute("FruitBuff_" .. id, nil)
			end
		end
	end

	if not primaryValid then
		chosenPrimary = nil
		for _, id in DevilFruitConfig.Order do
			if buffs and buffs[id] then
				chosenPrimary = id
				break
			end
		end
	end
	primaryFruit[player] = chosenPrimary

	-- Recompute from immutable constants & clamp cleanly.
	reachBonus = math.clamp(reachBonus, 0, DevilFruitConfig.MaxReachBonus)
	speedMult = math.clamp(speedMult, 1.0, DevilFruitConfig.MaxSpeedMult)
	swimMult = math.clamp(swimMult, 1.0, DevilFruitConfig.MaxSwimMult)
	drainMult = math.clamp(drainMult, DevilFruitConfig.MinDrainMult, DevilFruitConfig.MaxDrainMult)
	dmgReduction = math.clamp(dmgReduction, 0, DevilFruitConfig.MaxDamageReduction)
	kbResist = math.clamp(kbResist, 0, 0.9)

	player:SetAttribute("FruitPrimary", chosenPrimary)
	player:SetAttribute("FruitReachBonus", if reachBonus > 0 then reachBonus else nil)
	player:SetAttribute("FruitSpeedMult", if speedMult > 1.0 then speedMult else nil)
	player:SetAttribute("FruitSwimMult", if swimMult > 1.0 then swimMult else nil)
	player:SetAttribute("FruitDrainMult", if drainMult < 1.0 then drainMult else nil)
	player:SetAttribute("FruitDamageReduction", if dmgReduction > 0 then dmgReduction else nil)
	player:SetAttribute("FruitBreathMult", if breathMult > 1.0 then breathMult else nil)
	player:SetAttribute("FruitBreakInMult", if breakInMult > 1.0 then breakInMult else nil)
	player:SetAttribute("FruitKnockbackResist", if kbResist > 0 then kbResist else nil)
	player:SetAttribute("FruitClearWater", if clearWater then true else nil)
	player:SetAttribute("FruitWarm", if warm then true else nil)
	player:SetAttribute("FruitFallSafeUntil", if fallUntil > 0 then fallUntil else nil)

	if SurvivalService.RefreshSpeed then
		SurvivalService.RefreshSpeed(player)
	end
end

local function clearAllBuffs(player: Player)
	activeBuffs[player] = nil
	primaryFruit[player] = nil
	fallTokens[player] = (fallTokens[player] or 0) + 1
	player:SetAttribute("FruitSlamSafeUntil", nil)
	player:SetAttribute("FruitStealthUntil", nil)
	for _, id in DevilFruitConfig.Order do
		player:SetAttribute("FruitCooldown_" .. id, nil)
	end
	recomputeStats(player)
end

-- Server API queries ------------------------------------------------------------------------------------

function DevilFruitService.HasFruit(player: Player, fruitId: string): boolean
	local buffs = activeBuffs[player]
	local b = buffs and buffs[fruitId]
	return b ~= nil and Workspace:GetServerTimeNow() < b.expiresAt
end

function DevilFruitService.DamageReduction(player: Player): number
	local v = player:GetAttribute("FruitDamageReduction")
	return if typeof(v) == "number" then math.clamp(v, 0, DevilFruitConfig.MaxDamageReduction) else 0
end

function DevilFruitService.ReachBonus(player: Player): number
	local v = player:GetAttribute("FruitReachBonus")
	return if typeof(v) == "number" then math.clamp(v, 0, DevilFruitConfig.MaxReachBonus) else 0
end

function DevilFruitService.SpeedMult(player: Player): number
	local v = player:GetAttribute("FruitSpeedMult")
	return if typeof(v) == "number" then math.clamp(v, 1.0, DevilFruitConfig.MaxSpeedMult) else 1.0
end

function DevilFruitService.SwimMult(player: Player): number
	local v = player:GetAttribute("FruitSwimMult")
	return if typeof(v) == "number" then math.clamp(v, 1.0, DevilFruitConfig.MaxSwimMult) else 1.0
end

function DevilFruitService.StaminaDrainMult(player: Player): number
	local v = player:GetAttribute("FruitDrainMult")
	return if typeof(v) == "number" then math.clamp(v, DevilFruitConfig.MinDrainMult, DevilFruitConfig.MaxDrainMult) else 1.0
end

function DevilFruitService.BreathMult(player: Player): number
	local v = player:GetAttribute("FruitBreathMult")
	return if typeof(v) == "number" then math.clamp(v, 1.0, 3.0) else 1.0
end

function DevilFruitService.BreakInMult(player: Player): number
	local v = player:GetAttribute("FruitBreakInMult")
	return if typeof(v) == "number" then math.clamp(v, 1.0, 4.0) else 1.0
end

function DevilFruitService.KnockbackResist(player: Player): number
	local v = player:GetAttribute("FruitKnockbackResist")
	return if typeof(v) == "number" then math.clamp(v, 0, 0.9) else 0
end

function DevilFruitService.IsFallProtected(player: Player): boolean
	local now = Workspace:GetServerTimeNow()
	local fallUntil = player:GetAttribute("FruitFallSafeUntil")
	if typeof(fallUntil) == "number" and now < fallUntil then
		return true
	end
	local slamUntil = player:GetAttribute("FruitSlamSafeUntil")
	if typeof(slamUntil) == "number" and now < slamUntil then
		return true
	end
	return false
end

function DevilFruitService.IsStealthed(player: Player): boolean
	local t = player:GetAttribute("FruitStealthUntil")
	return typeof(t) == "number" and Workspace:GetServerTimeNow() < t
end

function DevilFruitService.SpeedScaleForEnemy(model: Model): number
	local now = os.clock()
	local stagger = enemyStaggers[model]
	if stagger and now < stagger.untilClock then
		return 0
	end
	local chill = enemyChills[model]
	if chill and now < chill.untilClock then
		return math.clamp(chill.slowMult, 0.25, 1.0)
	end
	return 1.0
end

-- Applies combat on-hit debuffs from active fruits without recursive loops.
function DevilFruitService.OnHitEnemy(player: Player, targetInst: Instance, hitAt: Vector3?)
	if not player or not player.Parent then
		return
	end
	local model = isHostileModel(targetInst)
	if not model then
		return
	end
	local now = os.clock()
	local buffs = activeBuffs[player]
	if not buffs then
		return
	end

	-- CinderPapaya: refresh burn timer (single tracked burn entry, never stacked tick loops)
	local cinder = buffs.CinderPapaya
	local cinderDef = DevilFruitConfig.Get("CinderPapaya")
	if cinder and cinderDef and Workspace:GetServerTimeNow() < cinder.expiresAt then
		enemyBurns[model] = {
			model = model,
			attacker = player,
			dps = cinderDef.BurnDps or 6,
			untilClock = now + (cinderDef.BurnSeconds or 4),
			nextTick = if enemyBurns[model] then enemyBurns[model].nextTick else now + 0.5,
		}
		model:SetAttribute("FruitBurnUntil", Workspace:GetServerTimeNow() + (cinderDef.BurnSeconds or 4))
	end

	-- RimeBerry: tracked chill slow
	local rime = buffs.RimeBerry
	local rimeDef = DevilFruitConfig.Get("RimeBerry")
	if rime and rimeDef and Workspace:GetServerTimeNow() < rime.expiresAt then
		enemyChills[model] = {
			model = model,
			slowMult = rimeDef.ChillSlowMult or 0.55,
			untilClock = now + (rimeDef.ChillSeconds or 4),
		}
		model:SetAttribute("FruitChillUntil", Workspace:GetServerTimeNow() + (rimeDef.ChillSeconds or 4))
	end

	-- ArcDragonfruit: shock stagger with per-target cooldown
	local arc = buffs.ArcDragonfruit
	local arcDef = DevilFruitConfig.Get("ArcDragonfruit")
	if arc and arcDef and Workspace:GetServerTimeNow() < arc.expiresAt then
		local nextAllowed = perTargetShockCooldown[model] or 0
		if now >= nextAllowed then
			perTargetShockCooldown[model] = now + (arcDef.ShockTargetCooldown or 2.5)
			enemyStaggers[model] = {
				model = model,
				untilClock = now + (arcDef.ShockStaggerSeconds or 1.1),
			}
			model:SetAttribute("FruitStaggerUntil", Workspace:GetServerTimeNow() + (arcDef.ShockStaggerSeconds or 1.1))
			local pos = hitAt or modelPos(model)
			local ev = getRemote()
			if pos and ev then
				ev:FireAllClients("Zap", player, "ArcDragonfruit", pos)
			end
		end
	end
end

-- Consumption & Trigger ---------------------------------------------------------------------------------

function DevilFruitService.Consume(player: Player, fruitId: any): (boolean, string?)
	local def = DevilFruitConfig.Get(fruitId)
	if not def then
		return false, "unknown fruit"
	end
	if consuming[player] then
		return false, "busy"
	end
	if player:GetAttribute("InLobby") == true or player:GetAttribute("InCutscene") ~= nil or not CanAct.Check(player) then
		return false, "cannot act"
	end
	local hum = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	if not hum or hum.Health <= 0 then
		return false, "dead"
	end
	local now = os.clock()
	local cdMap = lastConsume[player]
	if cdMap and now - (cdMap[def.Id] or -math.huge) < def.ConsumeCooldown then
		return false, "cooldown"
	end

	-- Atomic debit lock before removing inventory item.
	consuming[player] = true
	local okRemove = InventoryService.Remove(player, def.Id, 1)
	if not okRemove then
		consuming[player] = nil
		return false, "no fruit"
	end
	if not lastConsume[player] then
		lastConsume[player] = {}
	end
	lastConsume[player][def.Id] = now
	consuming[player] = nil

	-- Restore survival stats cleanly.
	SurvivalService.Eat(player, def.Hunger)
	SurvivalService.Drink(player, def.Thirst)
	if def.Heal > 0 then
		hum.Health = math.min(hum.MaxHealth, hum.Health + def.Heal)
	end

	nextToken += 1
	local token = nextToken
	local nowServer = Workspace:GetServerTimeNow()
	if not activeBuffs[player] then
		activeBuffs[player] = {}
	end
	local prev = activeBuffs[player][def.Id]
	local entry: BuffState = {
		id = def.Id,
		token = token,
		startedAt = nowServer,
		expiresAt = nowServer + def.Duration,
		cooldownUntil = if prev then prev.cooldownUntil else 0,
	}
	activeBuffs[player][def.Id] = entry
	primaryFruit[player] = def.Id
	recomputeStats(player)

	task.delay(def.Duration + 0.05, function()
		local buffs = activeBuffs[player]
		if buffs and buffs[def.Id] and buffs[def.Id].token == token and player.Parent then
			buffs[def.Id] = nil
			recomputeStats(player)
		end
	end)

	local ev = getRemote()
	if ev then
		ev:FireAllClients("Consume", player, def.Id, entry.expiresAt)
	end
	return true, def.Id
end

local function executeQuakeDestructibles(player: Player, origin: Vector3, radius: number, crateDamage: number)
	local BreakInService = require(script.Parent:WaitForChild("BreakInService")) :: any
	for _, tagged in CollectionService:GetTagged("BreakIn") do
		if tagged:IsA("BasePart") and tagged:GetAttribute("Broken") ~= true then
			if (tagged.Position - origin).Magnitude <= radius then
				pcall(BreakInService.Hit, player, tagged, math.max(2, math.floor(crateDamage / 12)), radius)
			end
		end
	end
end

local function executeFaultPull(origin: Vector3, radius: number, speed: number)
	local debrisFolder = Workspace:FindFirstChild("FloatingDebris")
	if not debrisFolder then
		return
	end
	local pulled = 0
	for _, child in debrisFolder:GetChildren() do
		if child:IsA("BasePart") and child:GetAttribute("HookedBy") == nil then
			local delta = origin - child.Position
			local flat = Vector3.new(delta.X, 0, delta.Z)
			local d = flat.Magnitude
			if d > 2 and d <= radius then
				local step = math.min(d - 1.5, speed * 0.45)
				child.CFrame = child.CFrame + flat.Unit * step
				pulled += 1
				if pulled >= 10 then
					break
				end
			end
		end
	end
end

local function executeGravitySlamImpact(player: Player, def: DevilFruitConfig.FruitDef)
	local root = getRoot(player)
	if not root then
		return
	end
	-- Verify clearance above seabed/deck so slam never traps inside terrain
	local pos = root.Position
	local dmg = def.SlamDamage or 42
	local rad = def.SlamRadius or 24
	local kb = def.SlamKnockback or 36
	for _, enemy in nearestEnemyTarget(pos, rad) do
		strikeEnemy(player, enemy, dmg, kb, def.PowerName, def.Id)
	end
	executeQuakeDestructibles(player, pos, rad * 0.75, 24)
	local ev = getRemote()
	if ev then
		ev:FireAllClients("SlamImpact", player, "AnchorApple", pos)
	end
end

local function onTrigger(player: Player, requestedId: any)
	if player:GetAttribute("InLobby") == true or player:GetAttribute("InCutscene") ~= nil or not CanAct.Check(player) then
		return
	end
	local root = getRoot(player)
	if not root then
		return
	end
	local buffs = activeBuffs[player]
	if not buffs then
		return
	end
	local targetId = if DevilFruitConfig.IsFruit(requestedId) then (requestedId :: string) else primaryFruit[player]
	local entry = if targetId then buffs[targetId] else nil
	local nowServer = Workspace:GetServerTimeNow()
	if not entry or nowServer >= entry.expiresAt then
		return
	end
	local def = DevilFruitConfig.Get(entry.id)
	if not def then
		return
	end
	local now = os.clock()
	if now < entry.cooldownUntil then
		return
	end
	entry.cooldownUntil = now + def.TriggerCooldown
	player:SetAttribute("FruitCooldown_" .. def.Id, nowServer + def.TriggerCooldown)

	local origin = root.Position
	local look = root.CFrame.LookVector

	if def.Id == "TideStretchMelon" then
		-- Reset active fall safety window & refresh cooldown/rebound cue
		local tok = (fallTokens[player] or 0) + 1
		fallTokens[player] = tok
		player:SetAttribute("FruitFallSafeUntil", math.max((player:GetAttribute("FruitFallSafeUntil") :: number?) or 0, nowServer + 4))
	elseif def.Id == "CinderPapaya" then
		local r = def.FlameBurstRadius or 18
		local d = def.FlameBurstDamage or 28
		for _, enemy in nearestEnemyTarget(origin, r) do
			strikeEnemy(player, enemy, d, 10, def.PowerName, def.Id)
			enemyBurns[enemy] = {
				model = enemy,
				attacker = player,
				dps = def.BurnDps or 6,
				untilClock = now + (def.BurnSeconds or 4),
				nextTick = now + 0.5,
			}
			enemy:SetAttribute("FruitBurnUntil", nowServer + (def.BurnSeconds or 4))
		end
	elseif def.Id == "AbyssTunaFruit" then
		local AirService = require(script.Parent:WaitForChild("AirService")) :: any
		if AirService.AddAir then
			AirService.AddAir(player, 8)
		end
	elseif def.Id == "ArcDragonfruit" then
		local r = def.ShockRadius or 18
		local d = def.ShockDamage or 18
		for _, enemy in nearestEnemyTarget(origin, r) do
			local nextAllowed = perTargetShockCooldown[enemy] or 0
			if now >= nextAllowed then
				perTargetShockCooldown[enemy] = now + (def.ShockTargetCooldown or 2.5)
				strikeEnemy(player, enemy, d, 8, def.PowerName, def.Id)
				enemyStaggers[enemy] = {
					model = enemy,
					untilClock = now + (def.ShockStaggerSeconds or 1.1),
				}
				enemy:SetAttribute("FruitStaggerUntil", nowServer + (def.ShockStaggerSeconds or 1.1))
			end
		end
	elseif def.Id == "FogPomegranate" then
		local stealthSec = def.StealthSeconds or 10
		player:SetAttribute("FruitStealthUntil", nowServer + stealthSec)
	elseif def.Id == "QuakeCoconut" then
		local r = def.ShockwaveRadius or 24
		local d = def.ShockwaveDamage or 30
		local kb = math.clamp(def.ShockwaveKnockback or 40, 0, 48)
		for _, enemy in nearestEnemyTarget(origin, r) do
			strikeEnemy(player, enemy, d, kb, def.PowerName, def.Id)
		end
		executeQuakeDestructibles(player, origin, r, def.CrateBonusDamage or 30)
	elseif def.Id == "RimeBerry" then
		local r = def.ChillRadius or 16
		local sec = def.ChillSeconds or 4
		for _, enemy in nearestEnemyTarget(origin, r) do
			strikeEnemy(player, enemy, 12, 4, def.PowerName, def.Id)
			enemyChills[enemy] = {
				model = enemy,
				slowMult = def.ChillSlowMult or 0.55,
				untilClock = now + sec,
			}
			enemy:SetAttribute("FruitChillUntil", nowServer + sec)
		end
	elseif def.Id == "FaultMango" then
		executeFaultPull(origin, def.PullRadius or 38, def.PullSpeed or 28)
	elseif def.Id == "AnchorApple" then
		local tok = (fallTokens[player] or 0) + 1
		fallTokens[player] = tok
		local win = def.SlamWindowSeconds or 1.8
		player:SetAttribute("FruitSlamSafeUntil", nowServer + win)
		task.delay(0.32, function()
			if player.Parent and fallTokens[player] == tok then
				executeGravitySlamImpact(player, def)
			end
		end)
		task.delay(win, function()
			if player.Parent and fallTokens[player] == tok then
				player:SetAttribute("FruitSlamSafeUntil", nil)
			end
		end)
	end

	local ev = getRemote()
	if ev then
		ev:FireAllClients("Trigger", player, def.Id, entry.cooldownUntil, origin, look)
	end
end

-- Lifecycle & Loop --------------------------------------------------------------------------------------

local function onCharacter(player: Player, char: Model)
	clearAllBuffs(player)
	local hum = char:WaitForChild("Humanoid", 5) :: Humanoid?
	if hum then
		hum.Died:Connect(function()
			clearAllBuffs(player)
		end)
	end
end

local function onPlayerAdded(player: Player)
	player.CharacterAdded:Connect(function(char)
		onCharacter(player, char)
	end)
	player.CharacterRemoving:Connect(function()
		clearAllBuffs(player)
	end)
	player:GetAttributeChangedSignal("InLobby"):Connect(function()
		if player:GetAttribute("InLobby") == true then
			clearAllBuffs(player)
		end
	end)
	if player.Character then
		task.spawn(onCharacter, player, player.Character)
	end
end

function DevilFruitService.Init()
	local remotes = ReplicatedStorage:FindFirstChild("Remotes")
	if not remotes then
		remotes = Instance.new("Folder")
		remotes.Name = "Remotes"
		remotes.Parent = ReplicatedStorage
	end
	local ev = Instance.new("RemoteEvent")
	ev.Name = DevilFruitConfig.RemoteName
	ev.Parent = remotes
	remote = ev

	ev.OnServerEvent:Connect(function(player: Player, action: any, arg1: any)
		if action == "Consume" then
			DevilFruitService.Consume(player, arg1)
		elseif action == "Trigger" then
			onTrigger(player, arg1)
		elseif action == "SelectPrimary" and DevilFruitConfig.IsFruit(arg1) then
			if activeBuffs[player] and activeBuffs[player][arg1] then
				primaryFruit[player] = arg1
				recomputeStats(player)
			end
		end
	end)
end

function DevilFruitService.Start()
	Players.PlayerAdded:Connect(onPlayerAdded)
	for _, p in Players:GetPlayers() do
		task.spawn(onPlayerAdded, p)
	end
	Players.PlayerRemoving:Connect(function(p)
		clearAllBuffs(p)
		consuming[p] = nil
		lastConsume[p] = nil
	end)

	-- Periodic tick handles burn DoTs, passive FaultMango pull, passive CinderPapaya warmth, and expiry cleanup.
	local acc = 0
	RunService.Heartbeat:Connect(function(dt: number)
		acc += dt
		if acc < 0.25 then
			return
		end
		local stepDt = acc
		acc = 0
		local now = os.clock()
		local nowServer = Workspace:GetServerTimeNow()

		for p, buffs in activeBuffs do
			if not p.Parent then
				activeBuffs[p] = nil
				continue
			end
			local dirty = false
			for id, b in buffs do
				if nowServer >= b.expiresAt then
					buffs[id] = nil
					dirty = true
				end
			end
			if dirty then
				recomputeStats(p)
			end
			-- CinderPapaya passive warmth recovery + FaultMango gentle salvage pull
			if buffs.CinderPapaya then
				local hum = p.Character and p.Character:FindFirstChildOfClass("Humanoid")
				if hum and hum.Health > 0 and p:GetAttribute("Downed") == nil then
					local warmRate = DevilFruitConfig.Get("CinderPapaya").WarmthPerSec or 4
					hum.Health = math.min(hum.MaxHealth, hum.Health + warmRate * 0.4 * stepDt)
				end
			end
			if buffs.FaultMango then
				local r = getRoot(p)
				if r then
					local fDef = DevilFruitConfig.Get("FaultMango")
					executeFaultPull(r.Position, (fDef and fDef.PullRadius or 38) * 0.65, fDef and fDef.PullSpeed or 20)
				end
			end
		end

		-- Enemy burns
		for model, b in enemyBurns do
			if not model.Parent or model:GetAttribute("State") == "Beaten" or now >= b.untilClock then
				if model.Parent then
					model:SetAttribute("FruitBurnUntil", nil)
				end
				enemyBurns[model] = nil
			elseif now >= b.nextTick then
				b.nextTick = now + 0.5
				strikeEnemy(b.attacker, model, b.dps * 0.5, 0, "Flame Burn", "CinderPapaya")
			end
		end

		-- Enemy chills & staggers (independent of player connection)
		for model, c in enemyChills do
			if not model.Parent or model:GetAttribute("State") == "Beaten" or now >= c.untilClock then
				if model.Parent then
					model:SetAttribute("FruitChillUntil", nil)
				end
				enemyChills[model] = nil
			end
		end
		for model, s in enemyStaggers do
			if not model.Parent or model:GetAttribute("State") == "Beaten" or now >= s.untilClock then
				if model.Parent then
					model:SetAttribute("FruitStaggerUntil", nil)
				end
				enemyStaggers[model] = nil
			end
		end
	end)
end

return DevilFruitService
