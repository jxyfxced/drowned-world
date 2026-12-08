--!strict
-- Health, hunger, thirst. Max values in Config. Server-owned; client only displays.
-- Hunger and thirst live on Player attributes ("Hunger", "Thirst"), which replicate to
-- every client. Health is the Humanoid's own Health, with Roblox's default regen removed
-- so only this service heals.
-- Other services feed players with SurvivalService.Eat / Drink (never from a client value).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))

local SurvivalService = {}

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
end

function SurvivalService.Drink(player: Player, amount: number)
	addTo(player, "Thirst", amount, Config.MAX_THIRST)
end

local function onCharacterAdded(player: Player, character: Model)
	-- Fresh life: full meters.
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

local function tick(player: Player, dt: number)
	local humanoid = getHumanoid(player)
	if not humanoid or humanoid.Health <= 0 then
		return -- dead or not spawned: meters wait for the next life
	end

	addTo(player, "Hunger", -Config.HUNGER_DRAIN_PER_SEC * dt, Config.MAX_HUNGER)
	addTo(player, "Thirst", -Config.THIRST_DRAIN_PER_SEC * dt, Config.MAX_THIRST)

	local hunger = (player:GetAttribute("Hunger") :: number?) or 0
	local thirst = (player:GetAttribute("Thirst") :: number?) or 0

	local emptyMeters = (if hunger <= 0 then 1 else 0) + (if thirst <= 0 then 1 else 0)
	if emptyMeters > 0 then
		humanoid:TakeDamage(Config.STARVE_DAMAGE_PER_SEC * emptyMeters * dt)
	elseif hunger > Config.MAX_HUNGER * Config.REGEN_THRESHOLD and thirst > Config.MAX_THIRST * Config.REGEN_THRESHOLD then
		humanoid.Health = math.min(humanoid.Health + Config.HEALTH_REGEN_PER_SEC * dt, humanoid.MaxHealth)
	end
end

function SurvivalService.Init()
	-- Nothing to create yet: attributes replicate on their own, and no client requests exist.
end

function SurvivalService.Start()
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
