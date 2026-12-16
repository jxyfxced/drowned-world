--!strict
-- Health, hunger, thirst. Max values in Config. Server-owned; client only displays.
-- Hunger and thirst live on Player attributes ("Hunger", "Thirst"), which replicate to
-- every client. Health is the Humanoid's own Health, with Roblox's default regen removed
-- so only this service heals.
-- Other services feed players with SurvivalService.Eat / Drink (never from a client value).
-- Player attributes "WellFed" (hunger and thirst both high: faster healing) and "Warm" (by the lit campfire at night:
-- slow healing) are set here; WellFed.client draws their glow.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))

local SurvivalService = {}

-- In a movie or just spawned: no harm (GearService.IsSafe; brother A 2026-12-11 "nothing should be able to harm you
-- 15s in"). Required lazily: GearService loads after this service.
local function safe(hum: Humanoid): boolean
	local player = Players:GetPlayerFromCharacter(hum.Parent)
	return player ~= nil and (require(script.Parent:WaitForChild("GearService")) :: any).IsSafe(player)
end

-- Loaded after this service: required when first needed.
local function RaftService(): any
	return require(script.Parent:WaitForChild("RaftService")) :: any
end
local function SupplyBench(): any
	return require(script.Parent:WaitForChild("SupplyBenchService")) :: any
end

local function getHumanoid(player: Player): Humanoid?
	local character = player.Character
	if not character then
		return nil
	end
	return character:FindFirstChildOfClass("Humanoid")
end

local function addTo(player: Player, attribute: string, amount: number, max: number)
	local current = player:GetAttribute(attribute)
	if typeof(current) ~= "number" then
		return
	end
	player:SetAttribute(attribute, math.clamp(current + amount, 0, max))
end

function SurvivalService.Eat(player: Player, amount: number)
	addTo(player, "Hunger", amount, Config.MAX_HUNGER)
	if amount > 0 then
		local meals = player:GetAttribute("Meals")
		player:SetAttribute("Meals", (if typeof(meals) == "number" then meals else 0) + 1) -- objective "Eat some food"
	end
end

function SurvivalService.Drink(player: Player, amount: number)
	addTo(player, "Thirst", amount, Config.MAX_THIRST)
end

local function onCharacterAdded(player: Player, character: Model)
	-- Fresh life: full meters, walking (not running).
	player:SetAttribute("Sprinting", nil)
	player:SetAttribute("Hunger", Config.MAX_HUNGER)
	player:SetAttribute("Thirst", Config.MAX_THIRST)

	-- Roblox adds a "Health" script that regenerates health; we own regen instead.
	local regen = character:WaitForChild("Health", 5)
	if regen and regen:IsA("Script") then
		regen:Destroy()
	end

	local humanoid = character:WaitForChild("Humanoid", 5)
	if humanoid and humanoid:IsA("Humanoid") then
		humanoid.MaxHealth = Config.MAX_HEALTH
		humanoid.Health = Config.MAX_HEALTH
	end
end

local function onPlayerAdded(player: Player)
	player:SetAttribute("Hunger", Config.MAX_HUNGER)
	player:SetAttribute("Thirst", Config.MAX_THIRST)
	player.CharacterAdded:Connect(function(character)
		onCharacterAdded(player, character)
	end)
	if player.Character then
		task.spawn(onCharacterAdded, player, player.Character)
	end
end

-- Sprint: the client asks (Shift / Run button); the server sets the speed, so it also knows who runs.
-- The Revive Shot's stim (DownedService: player attribute "StimUntil" = server time it ends) makes you faster a bit.
local function walkSpeed(player: Player): number
	local base = game:GetService("StarterPlayer").CharacterWalkSpeed
	if player:GetAttribute("OwnerFast") == true then
		base = math.max(base, Config.OWNER_ADMIN.WalkSpeed)
	end
	local stim = player:GetAttribute("StimUntil")
	if typeof(stim) == "number" and workspace:GetServerTimeNow() < stim then
		return base * Config.DOWNED.ShotBoostSpeed
	end
	return base
end

local function setSprint(player: Player, on: boolean)
	local humanoid = getHumanoid(player)
	if player:GetAttribute("Downed") ~= nil then
		return -- DownedService owns your speed while you're down
	end
	if on and (not Config.SPRINT.Enabled or not humanoid or humanoid.Health <= 0
		or ((player:GetAttribute("Thirst") :: number?) or 0) < Config.SPRINT.MinThirst) then
		on = false
	end
	player:SetAttribute("Sprinting", if on then true else nil)
	if humanoid then
		humanoid.WalkSpeed = if on then math.max(Config.SPRINT.Speed, walkSpeed(player)) else walkSpeed(player)
	end
end

-- Set your walk / run speed again (DownedService calls it when the stim starts and ends).
function SurvivalService.RefreshSpeed(player: Player)
	if player:GetAttribute("Downed") ~= nil then
		return
	end
	setSprint(player, player:GetAttribute("Sprinting") == true)
end

local function tick(player: Player, dt: number)
	local humanoid = getHumanoid(player)
	if not humanoid or humanoid.Health <= 0 then
		return -- dead or not spawned: meters wait for the next life
	end
	if player:GetAttribute("InLobby") == true then
		return -- on the Dock: no hunger or thirst before the voyage starts
	end

	local hungerMult, thirstMult = 1, 1
	if player:GetAttribute("Sprinting") == true then
		local root = humanoid.RootPart
		local v = if root then root.AssemblyLinearVelocity else Vector3.zero
		if Vector3.new(v.X, 0, v.Z).Magnitude >= Config.SPRINT.MovingSpeed then
			hungerMult, thirstMult = Config.SPRINT.HungerMult, Config.SPRINT.ThirstMult
		end
	end
	addTo(player, "Hunger", -Config.HUNGER_DRAIN_PER_SEC * hungerMult * dt, Config.MAX_HUNGER)
	addTo(player, "Thirst", -Config.THIRST_DRAIN_PER_SEC * thirstMult * dt, Config.MAX_THIRST)
	if player:GetAttribute("Sprinting") == true and ((player:GetAttribute("Thirst") :: number?) or 0) < Config.SPRINT.MinThirst then
		setSprint(player, false) -- too thirsty to run
	end

	local hunger = (player:GetAttribute("Hunger") :: number?) or 0
	local thirst = (player:GetAttribute("Thirst") :: number?) or 0

	-- Well fed (Config.WELL_FED) and warm by the lit campfire at night (Config.FIRE_WARM): attributes for the glow.
	local wellFed = hunger >= Config.MAX_HUNGER * Config.WELL_FED.Above and thirst >= Config.MAX_THIRST * Config.WELL_FED.Above
	if (player:GetAttribute("WellFed") == true) ~= wellFed then
		player:SetAttribute("WellFed", if wellFed then true else nil)
	end
	local warm = false
	if workspace:GetAttribute("IsNight") == true and humanoid.RootPart then
		local raft = RaftService().GetPlayRaft(player)
		local fire = raft and SupplyBench().LitFirePos(raft)
		warm = fire ~= nil and (humanoid.RootPart.Position - fire).Magnitude <= Config.FIRE_WARM.Radius
	end
	if (player:GetAttribute("Warm") == true) ~= warm then
		player:SetAttribute("Warm", if warm then true else nil)
	end
	if warm then
		humanoid.Health = math.min(humanoid.Health + Config.FIRE_WARM.HealPerSec * dt, humanoid.MaxHealth)
	end

	local emptyMeters = (if hunger <= 0 then 1 else 0) + (if thirst <= 0 then Config.THIRST_DAMAGE_MULT else 0)
	if emptyMeters > 0 then
		if safe(humanoid) then
			return
		end
		-- what hurt you last (Downed.client shows it when you go down: "why did I die?")
		player:SetAttribute("HurtBy", if hunger <= 0 then "Hunger" else "Thirst")
		player:SetAttribute("HurtAt", workspace:GetServerTimeNow())
		humanoid:TakeDamage(Config.STARVE_DAMAGE_PER_SEC * emptyMeters * dt)
	elseif hunger > Config.MAX_HUNGER * Config.REGEN_THRESHOLD and thirst > Config.MAX_THIRST * Config.REGEN_THRESHOLD then
		local mult = if wellFed then Config.WELL_FED.RegenMult else 1
		humanoid.Health = math.min(humanoid.Health + Config.HEALTH_REGEN_PER_SEC * mult * dt, humanoid.MaxHealth)
	end
end

function SurvivalService.Init()
	-- Remotes.Sprint: client -> server FireServer(on: boolean). Server checks the type, alive, thirst.
	local remotes = ReplicatedStorage:FindFirstChild("Remotes")
	if not remotes then
		remotes = Instance.new("Folder")
		remotes.Name = "Remotes"
		remotes.Parent = ReplicatedStorage
	end
	local sprint = Instance.new("RemoteEvent")
	sprint.Name = "Sprint"
	sprint.Parent = remotes
	sprint.OnServerEvent:Connect(function(player: Player, on: any)
		if typeof(on) ~= "boolean" then
			return
		end
		setSprint(player, on)
	end)
end

function SurvivalService.Start()
	-- Floating drinks (Config.DRINK_ITEMS): hooking one drinks it.
	local DebrisService = require(script.Parent:WaitForChild("DebrisService")) :: any
	for item, info in Config.DRINK_ITEMS do
		DebrisService.SetCatchHandler(item, function(player: Player, _amount: number, _part: BasePart): number
			SurvivalService.Drink(player, info.Thirst)
			return 1
		end)
	end
	-- Floating food (Config.FLOAT_FOOD_ITEMS): hooking one eats it.
	for item, info in Config.FLOAT_FOOD_ITEMS do
		DebrisService.SetCatchHandler(item, function(player: Player, _amount: number, _part: BasePart): number
			local FoodService = require(script.Parent:WaitForChild("FoodService")) :: any
			FoodService.Eat(player, item, info.Hunger) -- hunger plus this food's heal (Config.FOODS)
			return 1
		end)
	end
	Players.PlayerAdded:Connect(onPlayerAdded)
	for _, player in Players:GetPlayers() do
		task.spawn(onPlayerAdded, player)
	end

	while true do
		local dt = task.wait(Config.SURVIVAL_TICK_SECONDS)
		for _, player in Players:GetPlayers() do
			tick(player, dt)
		end
	end
end

return SurvivalService
