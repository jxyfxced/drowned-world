--!strict
-- Run goals, top-right (A-AI 2026-12-09; brother A: "amount found x/x ... only like 2 categories that everyone can
-- complete in the full run or speed run"):  🗺️ 3/10   👑 0/2
--   🗺️ places your crew found this run (crew raft attribute PlacesFound, DiscoveryService)
--   👑 bosses your crew beat this run (crew raft attributes Beat_<BossId>, Config.RUN_GOAL_BOSSES)
--   ❤️ things Mom left for you that your crew found (crew raft attribute MomTrail, Config.MOM.Trail)
-- A goal pops and turns gold when it goes up; a full one stays gold. Display only.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Places = require(Shared:WaitForChild("Places"))
local Icons = require(Shared:WaitForChild("Icons"))
local UiTheme = require(script.Parent:WaitForChild("UiTheme"))

local player = Players.LocalPlayer
local rafts = workspace:WaitForChild("Rafts")

local gui = Instance.new("ScreenGui")
gui.Name = "RunGoals"
gui.ResetOnSpawn = false
gui.Parent = player:WaitForChild("PlayerGui")

local bar = Instance.new("Frame")
bar.Name = "Bar"
bar.AnchorPoint = Vector2.new(1, 0)
bar.Position = UDim2.new(1, -14, 0, 8) -- top-right, under the mini map (set below)
bar.Size = UDim2.fromOffset(270, 44)
-- Under the mini map (brother A 2026-12-11: "mini map goes far top right").
local function underMap()
	local cam = workspace.CurrentCamera
	local px = (Config :: any).MinimapPx(if cam then cam.ViewportSize.Y else 720)
	bar.Position = UDim2.new(1, -14, 0, Config.MINIMAP.Top + px + (if px > 0 then 8 else 0))
end
underMap()
if workspace.CurrentCamera then
	workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(underMap)
end
bar.BackgroundColor3 = UiTheme.BODY
bar.BackgroundTransparency = 0.15
bar.Parent = gui
local corner = Instance.new("UICorner")
corner.CornerRadius = UDim.new(0, 14)
corner.Parent = bar
-- Chunky look (UiTheme): glossy sea blue, thick dark outline, shine.
UiTheme.Gloss(bar, Color3.fromRGB(70, 160, 230), Color3.fromRGB(30, 90, 170))
UiTheme.Outline(bar, UiTheme.INK, 4)
UiTheme.Shine(bar, 12)

local GOLD = Color3.fromRGB(255, 215, 90)

local function goal(name: string, order: number, icon: string): (TextLabel, UIScale)
	local t = Instance.new("TextLabel")
	t.Name = name
	t.BackgroundTransparency = 1
	t.Position = UDim2.fromScale((order - 1) / 3, 0)
	t.Size = UDim2.fromScale(1 / 3, 1)
	t.Font = UiTheme.TITLE_FONT
	t.TextSize = 24
	t.TextColor3 = UiTheme.TEXT
	t.TextStrokeTransparency = 0.5
	t.Parent = bar
	local s = Instance.new("UIScale")
	s.Parent = t
	local pic = Instance.new("TextLabel") -- the picture left of the count (its emoji until the picture loads)
	pic.Name = "IconBox"
	pic.BackgroundTransparency = 1
	pic.AnchorPoint = Vector2.new(0, 0.5)
	pic.Position = UDim2.new(0, -34, 0.5, 0) -- UIPadding moves children too
	pic.Size = UDim2.fromOffset(34, 34)
	pic.TextScaled = true
	pic.Font = Enum.Font.GothamBold
	pic.Parent = t
	Icons.Put(pic, icon, 0)
	local pad = Instance.new("UIPadding")
	pad.PaddingLeft = UDim.new(0, 36)
	pad.Parent = t
	return t, s
end
local placesLabel, placesPop = goal("Places", 1, "Map")
local bossLabel, bossPop = goal("Bosses", 2, "Crown")
-- Mom's trail (Config.MOM.Trail; crew raft attribute MomTrail, DiscoveryService): the things she left for you
local momLabel, momPop = goal("Mom", 3, "❤️")
local totalMom = 0
for _ in Config.MOM.Trail do
	totalMom += 1
end

local totalPlaces = #Places.MapList() -- the town and the outer ring (DiscoveryService counts both)
local totalBosses = #Config.RUN_GOAL_BOSSES
local last = { places = -1, bosses = -1, mom = -1 }

local function crewRaft(): Instance?
	local leaderId = player:GetAttribute("CrewLeaderId")
	return (if typeof(leaderId) == "number" then rafts:FindFirstChild(`Raft_{leaderId}`) else nil)
		or rafts:FindFirstChild(`Raft_{player.UserId}`)
end

local function pop(label: TextLabel, scale: UIScale)
	label.TextColor3 = GOLD
	scale.Scale = 1.5
	TweenService:Create(scale, TweenInfo.new(0.4, Enum.EasingStyle.Back), { Scale = 1 }):Play()
end

local function refresh()
	local raft = crewRaft()
	local places = if raft then tonumber(raft:GetAttribute("PlacesFound")) or 0 else 0
	local bosses = 0
	if raft then
		for _, id in Config.RUN_GOAL_BOSSES do
			if raft:GetAttribute("Beat_" .. id) == true then
				bosses += 1
			end
		end
	end
	local mom = if raft then tonumber(raft:GetAttribute("MomTrail")) or 0 else 0
	momLabel.Text = `{mom}/{totalMom}`
	if last.mom >= 0 and mom > last.mom then
		pop(momLabel, momPop)
	elseif mom < totalMom then
		momLabel.TextColor3 = UiTheme.TEXT
	else
		momLabel.TextColor3 = GOLD
	end
	placesLabel.Text = `{places}/{totalPlaces}`
	bossLabel.Text = `{bosses}/{totalBosses}`
	if last.places >= 0 and places > last.places then
		pop(placesLabel, placesPop)
	elseif places < totalPlaces then
		placesLabel.TextColor3 = UiTheme.TEXT
	end
	if last.bosses >= 0 and bosses > last.bosses then
		pop(bossLabel, bossPop)
	elseif bosses < totalBosses then
		bossLabel.TextColor3 = UiTheme.TEXT
	end
	if places >= totalPlaces then
		placesLabel.TextColor3 = GOLD
	end
	if bosses >= totalBosses then
		bossLabel.TextColor3 = GOLD
	end
	last.places, last.bosses, last.mom = places, bosses, mom
	gui.Enabled = player:GetAttribute("InLobby") ~= true and player:GetAttribute("InCutscene") == nil
	bar:SetAttribute("Places", places) -- for tests
	bar:SetAttribute("Bosses", bosses)
end

while true do
	refresh()
	task.wait(0.5)
end
