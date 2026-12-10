--!strict
-- HUD compass (brother A 2026-12-09: "simple compass with location logos"). A rounded bar under the day pill that
-- turns with the camera, like the compass bars in the big open-world games: N / E / S / W letters, small ticks,
-- and one round icon per place of the town (Places.luau, Config.ACT1_PLACES) at its real direction from you.
-- The icon in the middle (the one you look at) gets bigger and shows its name. Icons off the bar stick to its ends.
-- Display only. Tunables: Config "-- HUD compass strip" (COMPASS_*).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Places = require(Shared:WaitForChild("Places"))

if not Config.COMPASS_ENABLED then
	return
end

local player = Players.LocalPlayer
local rafts = workspace:WaitForChild("Rafts")

local WIDTH: number = Config.COMPASS_WIDTH
local HEIGHT: number = Config.COMPASS_HEIGHT
local VIEW: number = Config.COMPASS_VIEW_DEGREES
local ICON = 34
local WHITE = Color3.fromRGB(255, 255, 255)
local INK = Color3.fromRGB(50, 50, 56)

local function flatUnit(v: Vector3, fallback: Vector3): Vector3
	local f = Vector3.new(v.X, 0, v.Z)
	return if f.Magnitude > 1e-4 then f.Unit else fallback
end

local function wrap180(d: number): number
	return (d + 180) % 360 - 180
end

-- GUI ------------------------------------------------------------------------------------------------------
local gui = Instance.new("ScreenGui")
gui.Name = "Compass"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = true -- the very top of the screen, between the Roblox buttons
gui.Parent = player:WaitForChild("PlayerGui")

local strip = Instance.new("Frame")
strip.Name = "Strip"
strip.AnchorPoint = Vector2.new(0.5, 0)
strip.Position = UDim2.new(0.5, 0, 0, Config.COMPASS_TOP)
strip.Size = UDim2.fromOffset(WIDTH, HEIGHT)
strip.BackgroundColor3 = WHITE
strip.BackgroundTransparency = 0.25
strip.ClipsDescendants = true
strip.Parent = gui
local corner = Instance.new("UICorner")
corner.CornerRadius = UDim.new(1, 0)
corner.Parent = strip
local stroke = Instance.new("UIStroke")
stroke.Color = WHITE
stroke.Thickness = 2
stroke.Parent = strip

local notch = Instance.new("TextLabel") -- where you look: a small gold triangle under the bar
notch.Name = "Notch"
notch.AnchorPoint = Vector2.new(0.5, 0)
notch.Position = UDim2.new(0.5, 0, 0, Config.COMPASS_TOP + HEIGHT - 2)
notch.Size = UDim2.fromOffset(20, 14)
notch.BackgroundTransparency = 1
notch.Text = "▲"
notch.TextColor3 = Color3.fromRGB(255, 190, 40)
notch.TextStrokeTransparency = 0.4
notch.Font = Enum.Font.GothamBold
notch.TextSize = 16
notch.Parent = gui

local nameTag = Instance.new("TextLabel") -- the name of the place you just reached, under the day
nameTag.Name = "PlaceName"
nameTag.AnchorPoint = Vector2.new(0.5, 0)
nameTag.Position = UDim2.new(0.5, 0, 0, Config.DAY_PILL_TOP + 34) -- under the day pill
nameTag.Size = UDim2.fromOffset(260, 24)
nameTag.BackgroundTransparency = 1
nameTag.TextColor3 = WHITE
nameTag.TextStrokeTransparency = 0.2
nameTag.Font = Enum.Font.FredokaOne
nameTag.TextSize = 20
nameTag.Text = ""
nameTag.Parent = gui
local shownPlace: Places.Entry? = nil
local shownAt = -math.huge

type Mark = { bearing: number, gui: GuiObject }
local marks: { Mark } = {}
local LETTERS = { [0] = "N", [90] = "E", [180] = "S", [270] = "W" }
for b = 0, 345, 15 do
	local letter = LETTERS[b]
	local g: GuiObject
	if letter then
		local t = Instance.new("TextLabel")
		t.Text = letter
		t.Font = Enum.Font.FredokaOne
		t.TextSize = 22
		t.TextColor3 = if letter == "N" then Color3.fromRGB(226, 70, 60) else INK
		t.BackgroundTransparency = 1
		t.Size = UDim2.fromOffset(24, HEIGHT)
		g = t
	else
		local f = Instance.new("Frame")
		f.BackgroundColor3 = INK
		f.BackgroundTransparency = 0.5
		f.BorderSizePixel = 0
		f.Size = UDim2.fromOffset(2, if b % 45 == 0 then 12 else 7)
		g = f
	end
	g.Name = "Tick" .. b
	g.AnchorPoint = Vector2.new(0.5, 0.5)
	g.Position = UDim2.new(0.5, 0, 0.5, 0)
	g.ZIndex = 2
	g.Parent = strip
	table.insert(marks, { bearing = b, gui = g })
end

-- One round icon per place.
type PlaceIcon = { entry: Places.Entry, gui: Frame, label: TextLabel }
local icons: { PlaceIcon } = {}
for _, entry in Places.List() do
	local badge = Instance.new("Frame")
	badge.Name = "Place_" .. entry.Name
	badge.AnchorPoint = Vector2.new(0.5, 0.5)
	badge.Size = UDim2.fromOffset(ICON, ICON)
	badge.BackgroundColor3 = Color3.fromRGB(40, 150, 230)
	badge.ZIndex = 3
	badge.Parent = strip
	local round = Instance.new("UICorner")
	round.CornerRadius = UDim.new(1, 0)
	round.Parent = badge
	local ring = Instance.new("UIStroke")
	ring.Color = WHITE
	ring.Thickness = 2
	ring.Parent = badge
	local t = Instance.new("TextLabel")
	t.Size = UDim2.fromScale(1, 1)
	t.BackgroundTransparency = 1
	t.Text = entry.Icon
	t.TextScaled = true
	t.Font = Enum.Font.GothamBold
	t.TextColor3 = WHITE
	t.ZIndex = 4
	t.Parent = badge
	local pad = Instance.new("UIPadding")
	pad.PaddingTop = UDim.new(0.1, 0)
	pad.PaddingBottom = UDim.new(0.1, 0)
	pad.PaddingLeft = UDim.new(0.1, 0)
	pad.PaddingRight = UDim.new(0.1, 0)
	pad.Parent = t
	table.insert(icons, { entry = entry, gui = badge, label = t })
end
-- Home: your crew raft (brother A 2026-12-09: "home logo over raft"), orange so it stands out.
local homeEntry: Places.Entry = { Name = "Home", Title = "Your raft", Icon = "", Bearing = 0, Distance = 0 } -- drawn house below
do
	local proto = icons[1]
	if proto then
		local badge = proto.gui:Clone()
		badge.Name = "Place_Home"
		badge.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
		badge.Parent = strip
		local t = badge:FindFirstChildOfClass("TextLabel") :: TextLabel
		t.Text = ""
		require(script.Parent:WaitForChild("HomeIcon")).Draw(badge) -- plain orange-green house (no emoji)
		table.insert(icons, { entry = homeEntry, gui = badge, label = t })
	end
end

-- The crew raft's origin (same rule as PlacesView / RaftBuild).
local currentRaft: Instance? = nil
local currentTown: Vector3? = nil -- the town centre (Places.TownOf): places sit round it, the raft starts inside it
local function raftOrigin(): Vector3?
	local leaderId = player:GetAttribute("CrewLeaderId")
	local raft = (if typeof(leaderId) == "number" then rafts:FindFirstChild(`Raft_{leaderId}`) else nil)
		or rafts:FindFirstChild(`Raft_{player.UserId}`)
	currentRaft = raft
	if not raft then
		return nil
	end
	local x, z = raft:GetAttribute("OriginX"), raft:GetAttribute("OriginZ")
	if typeof(x) ~= "number" or typeof(z) ~= "number" then
		return nil
	end
	currentTown = Places.TownOf(raft)
	return Vector3.new(x, 0, z)
end

-- Per frame -----------------------------------------------------------------------------------------------
local half = VIEW / 2
local function xFor(offset: number): number
	return 0.5 + offset / VIEW
end

RunService.RenderStepped:Connect(function()
	local cam = workspace.CurrentCamera
	if not cam then
		return
	end
	local heading = Places.BearingOf(flatUnit(cam.CFrame.LookVector, Places.NORTH))
	strip:SetAttribute("Heading", math.floor(heading + 0.5) % 360) -- for tests

	for _, m in marks do
		local off = wrap180(m.bearing - heading)
		m.gui.Visible = math.abs(off) <= half
		if m.gui.Visible then
			m.gui.Position = UDim2.new(xFor(off), 0, 0.5, 0)
		end
	end

	local origin = raftOrigin()
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	local me = if root and root:IsA("BasePart") then root.Position else cam.CFrame.Position
	local best: PlaceIcon? = nil
	local bestOff = math.huge
	-- Fewer ❓ (brother A 2026-12-10: "lower amount of question marks"): only the nearest few places not found yet
	-- show; found places always show. Finding one lets the next ❓ appear.
	local nearUnknown: { [any]: boolean } = {}
	if origin then
		local unknown = {}
		for _, icon in icons do
			if icon.entry ~= homeEntry and not (currentRaft ~= nil and currentRaft:GetAttribute("Found_" .. icon.entry.Name) == true) then
				local c = (currentTown or origin) + Places.Offset(icon.entry.Bearing, icon.entry.Distance)
				table.insert(unknown, { icon = icon, d = Vector3.new(c.X - me.X, 0, c.Z - me.Z).Magnitude })
			end
		end
		table.sort(unknown, function(a, b)
			return a.d < b.d
		end)
		for i = 1, math.min(Config.COMPASS_UNKNOWN_SHOWN, #unknown) do
			nearUnknown[unknown[i].icon] = true
		end
	end
	for _, icon in icons do
		if not origin then
			icon.gui.Visible = false
			continue
		end
		if icon.entry ~= homeEntry and not (currentRaft ~= nil and currentRaft:GetAttribute("Found_" .. icon.entry.Name) == true)
			and not nearUnknown[icon] and not (currentRaft ~= nil and currentRaft:GetAttribute("Spotted_" .. icon.entry.Name) == true) then
			icon.gui.Visible = false
			continue
		end
		local centre = (if icon.entry == homeEntry then origin else currentTown or origin) + Places.Offset(icon.entry.Bearing, icon.entry.Distance)
		if icon.entry == homeEntry and (Vector3.new(centre.X - me.X, 0, centre.Z - me.Z)).Magnitude < Config.MARKER_HOME_HIDE then
			icon.gui.Visible = false -- you are home
			continue
		end
		local off = wrap180(Places.BearingOf(Vector3.new(centre.X - me.X, 0, centre.Z - me.Z)) - heading)
		local inside = math.abs(off) <= half - 6
		local centred = inside and math.abs(off) < 10
		local size = if centred then ICON + 8 elseif inside then ICON else ICON - 10
		-- Not found yet this run: a grey ❓ (DiscoveryService sets Found_<Name> on the crew raft).
		local known = icon.entry == homeEntry or (currentRaft ~= nil and currentRaft:GetAttribute("Found_" .. icon.entry.Name) == true)
		icon.label.Text = if known then icon.entry.Icon else "❓"
		icon.gui.BackgroundColor3 = if icon.entry == homeEntry then icon.gui.BackgroundColor3
			elseif known then Color3.fromRGB(40, 150, 230) else Color3.fromRGB(120, 130, 140)
		icon.gui.Visible = true
		icon.gui.Position = UDim2.new(if inside then xFor(off) elseif off < 0 then 0.05 else 0.95, 0, 0.5, 0)
		icon.gui.Size = UDim2.fromOffset(size, size)
		icon.gui.BackgroundTransparency = if inside then 0 else 0.35
		icon.gui.ZIndex = if centred then 5 else 3
		icon.label.ZIndex = icon.gui.ZIndex + 1
		if inside and math.abs(off) < bestOff then
			best, bestOff = icon, math.abs(off)
		end
	end
	-- The place name shows when you arrive somewhere, for NAME_SHOW_SECONDS, then fades (brother A 2026-12-09).
	local here: Places.Entry? = nil
	if origin then
		local bestD = math.huge
		for _, icon in icons do
			local centre = (if icon.entry == homeEntry then origin else currentTown or origin) + Places.Offset(icon.entry.Bearing, icon.entry.Distance)
			local d = Vector3.new(centre.X - me.X, 0, centre.Z - me.Z).Magnitude
			local r = if icon.entry == homeEntry then Config.MARKER_HOME_HIDE else Places.Radius(icon.entry) + 10
			if d < r and d < bestD then
				here, bestD = icon.entry, d
			end
		end
	end
	if here ~= shownPlace then
		shownPlace = here
		if here and player:GetAttribute("InCutscene") == nil then
			nameTag.Text = here.Title -- you're there: the name shows (and DiscoveryService marks it found)
			shownAt = os.clock()
		end
	end
	local age = os.clock() - shownAt
	nameTag.TextTransparency = math.clamp((age - Config.NAME_SHOW_SECONDS) / 1.5, 0, 1)
	nameTag.TextStrokeTransparency = 0.2 + 0.8 * nameTag.TextTransparency
	strip:SetAttribute("Looking", if best and bestOff < 10 then best.entry.Name else nil) -- for tests
end)
