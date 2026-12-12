--!strict
-- Glows that show how you feel (brother A's kept ideas, A-AI 2026-12-12). Looks only; SurvivalService decides:
--   "WellFed" (food and thirst both high, you heal faster): a soft gold glow and a few gold sparkles on you.
--   "Warm" (close to your raft's lit campfire at night, you heal slowly): a warm orange glow.
-- Every player's glow is drawn on this screen (crewmates see you are well fed). Local parts only, nothing is sent.
local Players = game:GetService("Players")

type Glow = { light: PointLight, sparks: ParticleEmitter }
local glows: { [Player]: Glow } = {}

local GOLD = Color3.fromRGB(255, 214, 110)
local WARM = Color3.fromRGB(255, 140, 60)

local function clear(player: Player)
	local g = glows[player]
	if g then
		g.light:Destroy()
		g.sparks:Destroy()
		glows[player] = nil
	end
end

local function update(player: Player)
	local fed = player:GetAttribute("WellFed") == true
	local warm = player:GetAttribute("Warm") == true
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	if not (fed or warm) or not root then
		clear(player)
		return
	end
	local g = glows[player]
	if not g or g.light.Parent ~= root then
		clear(player)
		local light = Instance.new("PointLight")
		light.Name = "FeelGlow"
		light.Shadows = false
		light.Parent = root
		local sparks = Instance.new("ParticleEmitter")
		sparks.Name = "FeelSparks"
		sparks.Texture = "rbxasset://textures/particles/sparkles_main.dds"
		sparks.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.35), NumberSequenceKeypoint.new(1, 0) })
		sparks.Lifetime = NumberRange.new(0.8, 1.4)
		sparks.Speed = NumberRange.new(0.6, 1.4)
		sparks.SpreadAngle = Vector2.new(180, 180)
		sparks.LightEmission = 1
		sparks.Parent = root
		g = { light = light, sparks = sparks }
		glows[player] = g
	end
	local glow = g :: Glow
	-- Warm wins the colour (you are by the fire); well fed adds the sparkles.
	glow.light.Color = if warm then WARM else GOLD
	glow.light.Brightness = if warm then 1.6 else 0.8
	glow.light.Range = if warm then 9 else 6
	glow.sparks.Color = ColorSequence.new(if warm then WARM else GOLD)
	glow.sparks.Rate = if fed then 3 else 1
end

local function watch(player: Player)
	for _, attr in { "WellFed", "Warm" } do
		player:GetAttributeChangedSignal(attr):Connect(function()
			update(player)
		end)
	end
	player.CharacterAdded:Connect(function(character)
		character:WaitForChild("HumanoidRootPart", 10)
		update(player)
	end)
	update(player)
end

Players.PlayerAdded:Connect(watch)
for _, p in Players:GetPlayers() do
	task.spawn(watch, p)
end
Players.PlayerRemoving:Connect(clear)
