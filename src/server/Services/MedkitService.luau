--!strict
-- Medkits (brother A 2026-12-09: "rare things like the medkit to revive, as in 100 Days at Sea"). Bought from Hank
-- (rare: Config.TRADER_ITEMS). When your health would drop under MEDKIT_SAVE_AT, one Medkit is used by itself and
-- you are back up at MEDKIT_HEAL_TO: no menu, no button (young kids). Player attribute "MedkitUsed" counts up each
-- time so the client can show "💊 Back up!".
--
-- Server API: MedkitService.Save(player, humanoid, incoming): boolean -- true = a Medkit was used (skip the damage)
--             MedkitService.ShowUse(player) -- the use look: a white kit with a red cross in the hand for a moment, and
--             the player attribute "HealAnim" counts up so the owner's client plays the short Heal clip (Downed.client).
--             Called for every Medkit use: saved by itself, Use in the bag, reviving a stranger (DownedService).
-- While you are down (player attribute "Downed") a Medkit is never used by itself: DownedService tries it once just
-- before you would go down, so a kit in your bag means you never fall.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local InventoryService = require(script.Parent:WaitForChild("InventoryService"))

local MedkitService = {}

function MedkitService.ShowUse(player: Player)
	player:SetAttribute("HealAnim", ((player:GetAttribute("HealAnim") :: number?) or 0) + 1)
	local character = player.Character
	local hand = character and (character:FindFirstChild("RightHand") or character:FindFirstChild("Right Arm"))
	if not (hand and hand:IsA("BasePart")) then
		return
	end
	local kit = Instance.new("Part")
	kit.Name = "MedkitInHand"
	kit.Size = Vector3.new(0.9, 0.65, 0.45)
	kit.Color = Color3.fromRGB(245, 245, 250)
	kit.Material = Enum.Material.SmoothPlastic
	kit.CanCollide = false
	kit.CanQuery = false
	kit.CanTouch = false
	kit.Massless = true
	kit.CFrame = hand.CFrame * CFrame.new(0, -0.55, -0.3)
	for _, size in { Vector3.new(0.5, 0.14, 0.47), Vector3.new(0.14, 0.5, 0.47) } do -- the red cross, both faces
		local bar = Instance.new("Part")
		bar.Size = size
		bar.Color = Color3.fromRGB(225, 45, 45)
		bar.Material = Enum.Material.SmoothPlastic
		bar.CanCollide = false
		bar.CanQuery = false
		bar.CanTouch = false
		bar.Massless = true
		bar.CFrame = kit.CFrame
		local w = Instance.new("WeldConstraint")
		w.Part0, w.Part1 = kit, bar
		w.Parent = bar
		bar.Parent = kit
	end
	local weld = Instance.new("WeldConstraint")
	weld.Part0, weld.Part1 = hand, kit
	weld.Parent = kit
	kit.Parent = character
	task.delay(1.2, function()
		kit:Destroy()
	end)
end

function MedkitService.Save(player: Player, humanoid: Humanoid, incoming: number): boolean
	if humanoid.Health <= 0 or humanoid.Health - incoming >= Config.MEDKIT_SAVE_AT then
		return false
	end
	if InventoryService.Get(player, "Medkit") <= 0 or not InventoryService.Remove(player, "Medkit", 1) then
		return false
	end
	humanoid.Health = math.max(humanoid.Health, humanoid.MaxHealth * Config.MEDKIT_HEAL_TO / 100)
	player:SetAttribute("MedkitUsed", ((player:GetAttribute("MedkitUsed") :: number?) or 0) + 1)
	MedkitService.ShowUse(player)
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	if root then
		local fx = Instance.new("ParticleEmitter")
		fx.Rate = 0
		fx.Color = ColorSequence.new(Color3.fromRGB(120, 255, 140))
		fx.Lifetime = NumberRange.new(0.6, 1.2)
		fx.Speed = NumberRange.new(4, 8)
		fx.SpreadAngle = Vector2.new(180, 180)
		fx.Size = NumberSequence.new(0.6, 0)
		fx.Parent = root
		fx:Emit(40)
		task.delay(2, function()
			fx:Destroy()
		end)
	end
	return true
end

local function watch(player: Player, character: Model)
	local humanoid = character:WaitForChild("Humanoid", 10)
	if not humanoid or not humanoid:IsA("Humanoid") then
		return
	end
	-- Damage that doesn't go through GearService.Hurt (hunger, drowning, falling): catch it on the way down.
	humanoid.HealthChanged:Connect(function(health)
		if health > 0 and health < Config.MEDKIT_SAVE_AT and player:GetAttribute("Downed") == nil then
			MedkitService.Save(player, humanoid, 0)
		end
	end)
end

function MedkitService.Init() end

function MedkitService.Start()
	local function join(player: Player)
		player.CharacterAdded:Connect(function(c)
			watch(player, c)
		end)
		if player.Character then
			watch(player, player.Character)
		end
	end
	Players.PlayerAdded:Connect(join)
	for _, p in Players:GetPlayers() do
		join(p)
	end
end

return MedkitService
