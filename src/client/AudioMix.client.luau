--!strict
-- Background sound for the whole game (brother A 2026-12-09: "high quality audio like popular games"):
-- * music by moment (2026-12-11 sound pass, Config.AUDIO_MUSIC): Results > Boss > Raid fight > underwater > Lobby >
--   raid night > night > day; the day is a playlist with quiet gaps; all crossfade; ducked under cutscene music;
-- * stings: nightfall, a day survived (dawn), raid alarm / boats sighted, raid beaten, down, back up, the win;
-- * little life: the raft creaks now and then, gulls call by day, hurt / eat / drink sounds, menus whoosh;
-- * ambience: the sea always, surf + gulls by day, crickets at night, a bubbly drone with everything muffled underwater;
-- * one-shots: a splash when you land in the water, a hit when your swing lands on anything with Health
--   (mimics, iguanas, bosses), a heavier one for the combo finisher.
-- Volumes: Config.AUDIO_* and the groups in Audio.luau.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")

local Audio = require(script.Parent:WaitForChild("Audio"))
local WaterFx = require(script.Parent:WaitForChild("WaterFx"))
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

local M = Config.AUDIO_MUSIC :: any
local music: { [string]: Sound } = {}
for _, name in { "Lobby", "Night", "RaidNight", "Raid", "Boss", "Under", "Results" } do
	music[name] = loop(M[name], "Music", "Music" .. name)
end
-- The day playlist: one track, then a quiet gap (only the sea and wind), then the next (Roblox's sound pages).
music.Day = loop(M.Day, "Music", "MusicDay")
music.Day.Looped = false
local dayIndex = 1
music.Day.Ended:Connect(function()
	local gap = Config.AUDIO_DAY_GAP
	task.delay(math.random(gap[1], gap[2]), function()
		if music.Day.IsPlaying then
			return -- already brought back early
		end
		dayIndex = dayIndex % #M.DayList + 1
		music.Day.SoundId = M.DayList[dayIndex]
		music.Day:Play()
	end)
end)
local amb: { [string]: Sound } = {}
for name in Config.AUDIO_AMBIENCE :: any do
	amb[name] = loop((Config.AUDIO_AMBIENCE :: any)[name], "Ambience", "Amb" .. name)
end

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

-- Fade a loop to its share of full volume; a silent one pauses (so only the tracks you hear stream) and picks up
-- where it left off when it comes back.
local fadeId: { [Sound]: number } = {}
local function fade(s: Sound, share: number)
	fadeId[s] = (fadeId[s] or 0) + 1
	local mine = fadeId[s]
	if share > 0 and not s.IsPlaying then
		s:Resume()
	end
	local t = TweenService:Create(s, FADE, { Volume = (s:GetAttribute("Full") :: number) * share })
	t:Play()
	if share <= 0 then
		t.Completed:Once(function()
			if fadeId[s] == mine and s.Volume <= 0.001 then
				s:Pause()
			end
		end)
	end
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

-- Your crew's raft name (the leader's raft), for the boss check.
local function crewRaftName(): string
	local leaderId = player:GetAttribute("CrewLeaderId")
	return `Raft_{if typeof(leaderId) == "number" then leaderId else player.UserId}`
end
local CollectionService = game:GetService("CollectionService")
local function bossFight(): boolean
	local name = crewRaftName()
	for _, m in CollectionService:GetTagged("BossBar") do
		if m:GetAttribute("BossActive") == true and m:GetAttribute("RaftName") == name and m:IsDescendantOf(workspace) then
			return true
		end
	end
	return false
end
-- Raiders close by (mimics with "Raider"), or raider boats coming in.
local function raidersNear(range: number): boolean
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local folder = workspace:FindFirstChild("Mimics")
	if not root or not folder then
		return false
	end
	for _, m in folder:GetChildren() do
		if m:IsA("Model") and m:GetAttribute("Raider") == true and (m:GetPivot().Position - root.Position).Magnitude < range then
			return true
		end
	end
	return false
end

local results = false -- after the win, until back on the Dock
local wasRaid = false
local state = ""
local function update()
	local night = workspace:GetAttribute("IsNight") == true
	local cut = player:GetAttribute("InCutscene") ~= nil
	local lobby = player:GetAttribute("InLobby") == true
	if lobby then
		results = false
	end
	local under = cameraUnderwater()
	local storm = player:GetAttribute("StormNight") == true and not lobby
	local raid = not lobby and (player:GetAttribute("DayRaid") == true
		or (player:GetAttribute("RaidNight") == true and raidersNear(Config.AUDIO_RAID_NEAR)))
	if wasRaid and not raid and not lobby and not raidersNear(400) and player:GetAttribute("Downed") == nil then
		Audio.Play("RaidWon") -- the raiders are gone
	end
	wasRaid = raid
	local boss = not lobby and bossFight()
	-- waking up: the sea and wind stay soft, then swell in as the scene ends (brother A 2026-12-10)
	local waking = player:GetAttribute("InCutscene") == "Wake"
	local pick = if results then "Results" elseif boss then "Boss" elseif raid then "Raid" elseif under then "Under"
		elseif lobby then "Lobby" elseif night and player:GetAttribute("RaidNight") == true then "RaidNight"
		elseif night then "Night" else "Day"
	local key = `{pick}{cut}{lobby}{under}{waking}{night}{storm}`
	if key == state then
		return
	end
	state = key
	local m = if cut then Config.AUDIO_MUSIC_CUTSCENE_DUCK else 1
	for name, track in music do
		fade(track, if name == pick then m else 0)
	end
	local w = if waking then 0.3 else 1
	local sea = not lobby
	fade(amb.Sea, if under then 0.3 elseif sea then w else 0)
	fade(amb.Wind, if under then 0 elseif lobby then 0.5 else w)
	fade(amb.Day, if night or under or not sea then 0 else w)
	fade(amb.Night, if night and not under and sea then 1 else 0)
	fade(amb.NightWind, if night and not under and sea then 1 else 0)
	fade(amb.Under, if under then 1 else 0)
	fade(amb.Dock, if lobby then 1 else 0)
	fade(amb.DockCreak, if lobby then 1 else 0)
	fade(amb.DockGulls, if lobby and not night then 1 else 0)
	fade(amb.Rain, if storm and not under then 1 else 0)
	fade(amb.Surf, if storm and not under then 1 else 0)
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
	local root = char:FindFirstChild("HumanoidRootPart") :: BasePart?
	local fall = 0 -- the fastest we fell since leaving the ground (the water slows us before the state changes)
	hum.StateChanged:Connect(function(old, new)
		if new == Enum.HumanoidStateType.Freefall then
			fall = 0
			task.spawn(function()
				while root and root.Parent and hum:GetState() == Enum.HumanoidStateType.Freefall do
					fall = math.max(fall, -root.AssemblyLinearVelocity.Y)
					task.wait()
				end
			end)
		elseif new == Enum.HumanoidStateType.Swimming and old == Enum.HumanoidStateType.Freefall then
			Audio.Play("Splash", root and root.Position)
			if root then
				-- water bits; jumping off a roof (a hard splash) also gets water on the screen
				local F = Config.WATER_FX.FallSpeed
				local seaY = Config.RAFT_DECK_Y + Config.WATER_SURFACE_OFFSET
				WaterFx.Splash(Vector3.new(root.Position.X, seaY, root.Position.Z), (fall - F.Soft) / (F.Hard - F.Soft))
			end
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
		elseif wasUnder and not under then
			WaterFx.Wet(Config.WATER_FX.SurfaceDrops) -- coming up: water runs off the screen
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

-- Stings and life (2026-12-11 sound pass) ---------------------------------------------------------------------------
local function atSea(): boolean
	return player:GetAttribute("InLobby") ~= true and player:GetAttribute("InCutscene") == nil
end
-- Nightfall: a short goodnight tune as the light goes.
-- Loaded early so the first nightfall doesn't fetch it right as everything else changes (phones).
task.delay(10, Audio.Warm, "Nightfall")
workspace:GetAttributeChangedSignal("IsNight"):Connect(function()
	if workspace:GetAttribute("IsNight") == true and atSea() then
		Audio.Play("Nightfall")
	end
end)
-- A day survived (dawn), and the win (SaveService notices).
local notice = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("SaveNotice") :: RemoteEvent
notice.OnClientEvent:Connect(function(kind: any)
	if kind == "Dawn" then
		Audio.Play("DayDone")
	elseif kind == "Ending" then
		results = true
		Audio.Play("Win")
	end
end)
-- Raids: the bell on a raid night, the horn when raider boats are sighted.
player:GetAttributeChangedSignal("RaidNight"):Connect(function()
	if player:GetAttribute("RaidNight") == true then
		Audio.Play("Alarm")
	end
end)
player:GetAttributeChangedSignal("DayRaid"):Connect(function()
	if player:GetAttribute("DayRaid") == true then
		Audio.Play("ShipHorn")
		task.delay(1.5, function()
			Audio.Play("Alarm")
		end)
	end
end)
-- Down, and back up.
player:GetAttributeChangedSignal("Downed"):Connect(function()
	if player:GetAttribute("Downed") ~= nil then
		Audio.Play("Down")
	else
		local hum = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
		if hum and hum.Health > 0 then
			Audio.Play("Revive")
		end
	end
end)
-- Hurt (a grunt), eating (a crunch), drinking (a gulp).
local lastHurt = 0
local function hookHurt(char: Model)
	local hum = char:WaitForChild("Humanoid", 10) :: Humanoid?
	if not hum then
		return
	end
	local last = hum.Health
	hum.HealthChanged:Connect(function(hp: number)
		if hp < last - 3 and hp > 0 and player:GetAttribute("Downed") == nil and os.clock() - lastHurt > 0.5 then
			lastHurt = os.clock()
			Audio.Play("Hurt")
		end
		last = hp
	end)
end
player.CharacterAdded:Connect(hookHurt)
if player.Character then
	task.spawn(hookHurt, player.Character)
end
local lastMeter = { Hunger = player:GetAttribute("Hunger"), Thirst = player:GetAttribute("Thirst") }
for name, sound in { Hunger = "Eat", Thirst = "Drink" } do
	player:GetAttributeChangedSignal(name):Connect(function()
		local v = player:GetAttribute(name)
		local before = lastMeter[name]
		lastMeter[name] = v
		if typeof(v) == "number" and typeof(before) == "number" and v >= before + 3 then
			Audio.Play(sound)
		end
	end)
end
-- Menus: a soft whoosh open, a tap closed.
local MENUS = { InventoryPanel = true, CraftPanel = true, Shop = true, FishLogbook = true, CrewPanel = true, Controls = true, MissingView = true }
local playerGui = player:WaitForChild("PlayerGui")
local function hookMenu(g: Instance)
	if g:IsA("ScreenGui") and MENUS[g.Name] then
		g:GetPropertyChangedSignal("Enabled"):Connect(function()
			Audio.Play(if g.Enabled then "UiOpen" else "UiClose")
		end)
	end
end
for _, g in playerGui:GetChildren() do
	hookMenu(g)
end
playerGui.ChildAdded:Connect(hookMenu)
-- The raft creaks now and then; gulls call by day.
task.spawn(function()
	while true do
		task.wait(math.random(18, 40))
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if root and atSea() and not cameraUnderwater() then
			Audio.Play("Creak", root.Position + Vector3.new(math.random(-8, 8), -2, math.random(-8, 8)))
		end
	end
end)
task.spawn(function()
	while true do
		task.wait(math.random(25, 55))
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if root and atSea() and workspace:GetAttribute("IsNight") ~= true and not cameraUnderwater() then
			local a = math.random() * math.pi * 2
			Audio.Play("Gull", root.Position + Vector3.new(math.cos(a) * 40, 25, math.sin(a) * 40))
		end
	end
end)
