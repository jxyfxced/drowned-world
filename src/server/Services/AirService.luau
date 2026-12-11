--!strict
-- Air underwater (brother A 2026-12-09: "a lot more drowned ... learn underwater games"; research
-- study-underwater-chests-npcs.md: Raft / Subnautica style, gentle for kids). With your head in the water your air
-- goes down (faster deeper, Config.AIR_DEEP); at the surface it fills in AIR_REFILL_SECONDS. With none left you lose
-- AIR_DROWN_DAMAGE health a second, never an instant death, so there's always time to swim up.
-- Player attributes (the HUD reads them): Air (seconds left), AirMax. Air Tanks (Hank's shop) add AIR_TANK_SECONDS.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local InventoryService = require(script.Parent:WaitForChild("InventoryService"))

local AirService = {}

-- In a movie or just spawned: no harm (GearService.IsSafe; brother A 2026-12-11 "nothing should be able to harm you
-- 15s in"). Required lazily: GearService loads after this service.
local function safe(hum: Humanoid): boolean
	local player = Players:GetPlayerFromCharacter(hum.Parent)
	return player ~= nil and (require(script.Parent:WaitForChild("GearService")) :: any).IsSafe(player)
end

local function surfaceY(): number
	return Config.RAFT_DECK_Y + Config.WATER_SURFACE_OFFSET
end

local function headInWater(head: BasePart): boolean
	local p = head.Position
	local ok, mats = pcall(function()
		return workspace.Terrain:ReadVoxels(Region3.new(p - Vector3.new(2, 2, 2), p + Vector3.new(2, 2, 2)):ExpandToGrid(4), 4)
	end)
	return ok and mats[1] and mats[1][1] and mats[1][1][1] == Enum.Material.Water and p.Y < surfaceY() - 0.6 or false
end

function AirService.MaxAir(player: Player): number
	local tanks = math.min(InventoryService.Get(player, "AirTank"), Config.AIR_TANK_MAX)
	local scuba = if InventoryService.Get(player, "ScubaGear") > 0 then Config.SCUBA_SECONDS else 0
	return Config.AIR_SECONDS + tanks * Config.AIR_TANK_SECONDS + scuba
end

local function tick(dt: number)
	for _, player in Players:GetPlayers() do
		local char = player.Character
		local head = char and char:FindFirstChild("Head") :: BasePart?
		local hum = char and char:FindFirstChildOfClass("Humanoid")
		if not head or not hum or hum.Health <= 0 then
			continue
		end
		local max = AirService.MaxAir(player)
		local air = (player:GetAttribute("Air") :: number?) or max
		if headInWater(head) then
			local depth = surfaceY() - head.Position.Y
			local rate = 1
			for _, step in Config.AIR_DEEP do
				if depth >= step.Depth then
					rate = step.Rate
				end
			end
			air = math.max(0, air - dt * rate)
			if air <= 0 and not safe(hum) then
				hum:TakeDamage(Config.AIR_DROWN_DAMAGE * dt)
			end
		else
			air = math.min(max, air + dt * max / Config.AIR_REFILL_SECONDS)
		end
		if player:GetAttribute("AirMax") ~= max then
			player:SetAttribute("AirMax", max)
		end
		-- Round so we don't send a change every tick for nothing.
		local shown = math.floor(air * 10 + 0.5) / 10
		if player:GetAttribute("Air") ~= shown then
			player:SetAttribute("Air", shown)
		end
	end
end

function AirService.Init() end

function AirService.Start()
	task.spawn(function()
		while true do
			local t0 = os.clock()
			task.wait(Config.AIR_TICK)
			tick(os.clock() - t0)
		end
	end)
	Players.PlayerAdded:Connect(function(p)
		p.CharacterAdded:Connect(function()
			p:SetAttribute("Air", AirService.MaxAir(p))
		end)
	end)
end

return AirService
