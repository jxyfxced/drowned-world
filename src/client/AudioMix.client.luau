--!strict
-- Background sound for the whole game (brother A 2026-12-09: "high quality audio like popular games"):
-- * music: a bright day tune, a tense night tune, crossfaded at dusk/dawn; ducked while a cutscene plays its own music;
-- * ambience: the sea always, surf + gulls by day, crickets at night, a bubbly drone with everything muffled underwater;
-- * one-shots: a splash when you land in the water, a hit when your swing lands on anything with Health
--   (mimics, iguanas, bosses), a heavier one for the combo finisher.
-- Volumes: Config.AUDIO_* and the groups in Audio.luau.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")

local Audio = require(script.Parent:WaitForChild("Audio"))
local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))

local player = Players.LocalPlayer
local FADE = TweenInfo.new(2.5)

local function loop(def: { Id: string, Volume: number }, group: string, name: string): Sound
	local s = Instance.new("Sound")
	s.Name = name
	s.SoundId = def.Id
	s.Looped = true
	s.Volume = 0
	s.SoundGroup = Audio.Group(group)
	s.Parent = SoundService
	s:SetAttribute("Full", def.Volume)
	s:Play()
	return s
end

local music = {
	Day = loop(Config.AUDIO_MUSIC.Day, "Music", "MusicDay"),
	Night = loop(Config.AUDIO_MUSIC.Night, "Music", "MusicNight"),
}
local amb = {
	Sea = loop(Config.AUDIO_AMBIENCE.Sea, "Ambience", "AmbSea"),
	Day = loop(Config.AUDIO_AMBIENCE.Day, "Ambience", "AmbDay"),
	Night = loop(Config.AUDIO_AMBIENCE.Night, "Ambience", "AmbNight"),
	Under = loop(Config.AUDIO_AMBIENCE.Under, "Ambience", "AmbUnder"),
	Wind = loop(Config.AUDIO_AMBIENCE.Wind, "Ambience", "AmbWind"),
}

-- Underwater muffle on music + ambience + sfx (a low-pass via EqualizerSoundEffect).
local muffles: { EqualizerSoundEffect } = {}
for _, name in { "Music", "Ambience", "Sfx" } do
	local eq = Instance.new("EqualizerSoundEffect")
	eq.HighGain = 0
	eq.MidGain = 0
	eq.LowGain = 0
	eq.Enabled = false
	eq.Parent = Audio.Group(name)
	table.insert(muffles, eq)
end

-- Underwater look: a blue-green tint and a soft blur, so diving reads as "in the sea" (research: shallow water is
-- bright turquoise, deeper darker).
local Lighting = game:GetService("Lighting")
local tint = Instance.new("ColorCorrectionEffect")
tint.Name = "UnderwaterTint"
tint.Enabled = false
tint.TintColor = Color3.fromRGB(120, 205, 230)
tint.Saturation = 0.1
tint.Contrast = 0.05
tint.Parent = Lighting
local blur = Instance.new("BlurEffect")
blur.Name = "UnderwaterBlur"
blur.Size = 3
blur.Enabled = false
blur.Parent = Lighting

local function fade(s: Sound, share: number)
	TweenService:Create(s, FADE, { Volume = (s:GetAttribute("Full") :: number) * share }):Play()
end

local function cameraUnderwater(): boolean
	local cam = workspace.CurrentCamera
	if not cam then
		return false
	end
	local p = cam.CFrame.Position
	local ok, mats = pcall(function()
		return workspace.Terrain:ReadVoxels(Region3.new(p - Vector3.new(2, 2, 2), p + Vector3.new(2, 2, 2)):ExpandToGrid(4), 4)
	end)
	return ok and mats[1] and mats[1][1] and mats[1][1][1] == Enum.Material.Water or false
end

local state = ""
local function update()
	local night = workspace:GetAttribute("IsNight") == true
	local cut = player:GetAttribute("InCutscene") ~= nil
	local lobby = player:GetAttribute("InLobby") == true
	local under = cameraUnderwater()
	-- waking up: the sea and wind stay soft, then swell in as the scene ends (brother A 2026-12-10)
	local waking = player:GetAttribute("InCutscene") == "Wake"
	local key = `{night}{cut}{lobby}{under}{waking}`
	if key == state then
		return
	end
	state = key
	local m = if cut then Config.AUDIO_MUSIC_CUTSCENE_DUCK else 1
	fade(music.Day, if night then 0 else m)
	fade(music.Night, if night then m else 0)
	local w = if waking then 0.3 else 1
	fade(amb.Sea, if under then 0.3 else w)
	fade(amb.Wind, if under then 0 else w)
	fade(amb.Day, if night or under then 0 else w)
	fade(amb.Night, if night and not under then 1 else 0)
	fade(amb.Under, if under then 1 else 0)
	tint.Enabled = under
	blur.Enabled = under
	for _, eq in muffles do
		eq.Enabled = under
		eq.HighGain = if under then -30 else 0
		eq.MidGain = if under then -12 else 0
	end
end
task.spawn(function()
	while true do
		update()
		task.wait(0.25)
	end
end)

-- Splash when you land in the water, bubbles when you dive under.
local function hookCharacter(char: Model)
	local hum = char:WaitForChild("Humanoid", 10) :: Humanoid?
	if not hum then
		return
	end
	hum.StateChanged:Connect(function(old, new)
		if new == Enum.HumanoidStateType.Swimming and old == Enum.HumanoidStateType.Freefall then
			local root = char:FindFirstChild("HumanoidRootPart") :: BasePart?
			Audio.Play("Splash", root and root.Position)
		end
	end)
end
player.CharacterAdded:Connect(hookCharacter)
if player.Character then
	task.spawn(hookCharacter, player.Character)
end
local wasUnder = false
task.spawn(function()
	while true do
		local under = cameraUnderwater()
		if under and not wasUnder then
			Audio.Play("Bubbles")
		end
		wasUnder = under
		task.wait(0.3)
	end
end)

-- Hits: anything that keeps a Health attribute (mimics, iguanas, bosses) thuds when it drops close to you.
local watched: { [Instance]: boolean } = {}
local function watch(model: Instance)
	if watched[model] or model:GetAttribute("Health") == nil then
		return
	end
	watched[model] = true
	local last = model:GetAttribute("Health") :: number
	model:GetAttributeChangedSignal("Health"):Connect(function()
		local hp = model:GetAttribute("Health")
		if typeof(hp) ~= "number" then
			return
		end
		if hp < last then
			local pos = if model:IsA("Model") then model:GetPivot().Position elseif model:IsA("BasePart") then model.Position else nil
			local combo = player:GetAttribute("Combo")
			Audio.Play(if combo == 3 then "HitBig" else "Hit", pos)
		end
		last = hp
	end)
	model.Destroying:Connect(function()
		watched[model] = nil
	end)
end
local function watchFolder(name: string)
	task.spawn(function()
		local folder = workspace:WaitForChild(name, 120)
		if not folder then
			return
		end
		for _, d in folder:GetDescendants() do
			watch(d)
		end
		folder.DescendantAdded:Connect(function(d)
			task.defer(watch, d)
		end)
	end)
end
for _, name in { "Mimics", "Iguanas", "HoodBosses" } do
	watchFolder(name)
end

-- A soft pop when anything lands in your bag (Item_<Name> attributes go up); coins chime.
local lastItem: { [string]: number } = {}
for name, v in player:GetAttributes() do
	if typeof(v) == "number" then
		lastItem[name] = v
	end
end
local lastPop = 0
player.AttributeChanged:Connect(function(name)
	local v = player:GetAttribute(name)
	if typeof(v) ~= "number" then
		return
	end
	local before = lastItem[name] or 0
	lastItem[name] = v
	if v <= before or os.clock() - lastPop < 0.08 then
		return
	end
	if name == "Item_Coins" then
		lastPop = os.clock()
		Audio.Play("Coin")
	elseif name:sub(1, 5) == "Item_" then
		lastPop = os.clock()
		Audio.Play("Pickup")
	end
end)
