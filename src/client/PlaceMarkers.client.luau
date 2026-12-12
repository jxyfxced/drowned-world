--!strict
-- Markers (brother A 2026-12-09, later: "location markers should only be on maps; in game you see the icon of the
-- quest or boss, not the place"): a ❗ over each place where a missing person of your crew still waits, a 💀 over a
-- boss until it is beaten, and the house over your raft. Place names live on the map (PlacesView) only.
-- Before (brother A 2026-12-09: "logos also visible above biome like home logo over raft", "visible no matter
-- the distance, also next to logo the distance from it"). A round icon floats high over every place of the town
-- (Places.luau, Config.ACT1_PLACES) and a house icon over your crew's raft, always on top and at any distance, with
-- the distance next to it. A marker hides when you are at that place, and during cutscenes.
-- Display only: nothing here is sent to the server. Tunables: Config "-- Place markers" (MARKER_*).

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Places = require(Shared:WaitForChild("Places"))
local HudZones = require(script.Parent:WaitForChild("HudZones"))
local UI = (Config :: any).UI_PHONE

if not Config.MARKERS_ENABLED then
	return
end

local player = Players.LocalPlayer
local rafts = workspace:WaitForChild("Rafts")
local WHITE = Color3.fromRGB(255, 255, 255)
local SIZE: number = Config.MARKER_SIZE

type Marker = { at: Vector3, gui: Frame, dist: TextLabel, radius: number, entry: Places.Entry?, label: TextLabel, badge: Frame, icon: string, boss: Model?, active: boolean?, who: string? }
local markers: { Marker } = {}

-- One ScreenGui; each marker is a frame placed over its spot every frame (WorldToViewportPoint).
local screen = Instance.new("ScreenGui")
screen.Name = "PlaceMarkers"
screen.ResetOnSpawn = false
screen.IgnoreGuiInset = true
screen.DisplayOrder = -1 -- under the HUD
screen.Parent = player:WaitForChild("PlayerGui")

local function make(name: string, icon: string, color: Color3, radius: number, entry: Places.Entry?): Marker
	local gui = Instance.new("Frame")
	gui.Name = "Marker_" .. name
	gui.AnchorPoint = Vector2.new(0.5, 0.5)
	gui.BackgroundTransparency = 1
	gui.Size = UDim2.fromOffset(SIZE, SIZE)
	gui.Visible = false
	gui.Parent = screen
	local badge = Instance.new("Frame")
	badge.Name = "Badge"
	badge.Size = UDim2.fromOffset(SIZE, SIZE)
	badge.BackgroundColor3 = color
	badge.Parent = gui
	local round = Instance.new("UICorner")
	round.CornerRadius = UDim.new(1, 0)
	round.Parent = badge
	local ring = Instance.new("UIStroke")
	ring.Color = WHITE
	ring.Thickness = 2
	ring.Parent = badge
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(0.8, 0.8)
	label.Position = UDim2.fromScale(0.1, 0.1)
	label.BackgroundTransparency = 1
	label.TextScaled = true
	label.Font = Enum.Font.GothamBold
	label.TextColor3 = WHITE
	label.Text = icon
	label.Parent = badge
	local dist = Instance.new("TextLabel")
	dist.Name = "Distance"
	dist.Position = UDim2.fromOffset(SIZE + 4, 0)
	dist.Size = UDim2.fromOffset(66, SIZE)
	dist.BackgroundTransparency = 1
	dist.TextXAlignment = Enum.TextXAlignment.Left
	dist.Font = Enum.Font.FredokaOne
	dist.TextSize = 18
	dist.TextColor3 = WHITE
	dist.TextStrokeTransparency = 0.3
	dist.Parent = gui
	local m: Marker = { at = Vector3.zero, gui = gui, dist = dist, radius = radius, entry = entry, label = label, badge = badge, icon = icon }
	table.insert(markers, m)
	return m
end

for _, entry in Places.List() do
	make(entry.Name, entry.Icon, Color3.fromRGB(40, 150, 230), Places.Radius(entry), entry)
end
local home = make("Home", "", Color3.fromRGB(255, 255, 255), Config.MARKER_HOME_HIDE, nil)
require(script.Parent:WaitForChild("HomeIcon")).Draw(home.badge) -- plain orange-green house (no emoji)

-- Bosses (tag "BossBar", attribute BossName): a red 💀 over them until beaten.
local function addBoss(model: Instance)
	if not model:IsA("Model") then
		return
	end
	for _, m in markers do
		if m.boss == model then
			return
		end
	end
	local m = make("Boss", "💀", Color3.fromRGB(220, 50, 50), 40, nil)
	m.boss = model
	m.active = false
end
for _, b in CollectionService:GetTagged("BossBar") do
	addBoss(b)
end
CollectionService:GetInstanceAddedSignal("BossBar"):Connect(addBoss)

-- The crew raft and its origin (same rule as Compass / PlacesView).
local function crewRaft(): Model?
	local leaderId = player:GetAttribute("CrewLeaderId")
	local raft = (if typeof(leaderId) == "number" then rafts:FindFirstChild(`Raft_{leaderId}`) else nil)
		or rafts:FindFirstChild(`Raft_{player.UserId}`)
	return if raft and raft:IsA("Model") then raft else nil
end

-- FPS segment 2 (docs/perf.md): a place's top is measured once (it was a whole-model GetBoundingBox for every place
-- 10 times a second); GUI properties are written only when they change.
local topCache: { [string]: number } = {}
local function topOf(name: string): number
	local cached = topCache[name]
	if cached then
		return cached
	end
	local view = workspace:FindFirstChild("TownView")
	local model = view and view:FindFirstChild(name)
	if model and model:IsA("Model") and #model:GetChildren() > 0 then
		local cf, size = model:GetBoundingBox()
		topCache[name] = cf.Position.Y + size.Y / 2
		return topCache[name]
	end
	return Config.MARKER_DEFAULT_TOP
end

local function set(obj: Instance, prop: string, value: any)
	if (obj :: any)[prop] ~= value then
		(obj :: any)[prop] = value
	end
end

-- Where each marker is (10 times a second), then place them on screen every frame.
local hidden = true
local acc = 1
RunService.Heartbeat:Connect(function(dt: number)
	acc += dt
	if acc < 0.1 then
		return
	end
	acc = 0
	local raft = crewRaft()
	local x, z = if raft then raft:GetAttribute("OriginX") else nil, if raft then raft:GetAttribute("OriginZ") else nil
	hidden = player:GetAttribute("InCutscene") ~= nil or typeof(x) ~= "number" or typeof(z) ~= "number"
	if hidden then
		return
	end
	local origin = Vector3.new(x :: number, 0, z :: number)
	-- Which places hold a missing person this crew hasn't found yet (raft "Missing", CampService).
	local wanted: { [string]: string } = {}
	local list = raft and raft:GetAttribute("Missing")
	if typeof(list) == "string" then
		for _, pair in string.split(list, ",") do
			local who, place = string.match(pair, "^(.-):(.*)$")
			if who and place and raft:GetAttribute("Met_" .. string.gsub(who, "[^%w_]", "")) ~= true
				and Places.MissingKnown(raft, place) then
				wanted[place] = who
			end
		end
	end
	for _, m in markers do
		if m.boss then
			local model = m.boss
			local alive = model.Parent ~= nil and model:GetAttribute("BossState") ~= "Won"
				and (model:GetAttribute("RaftName") == nil or (raft ~= nil and model:GetAttribute("RaftName") == raft.Name))
			m.active = alive
			if alive then
				local cf, size = model:GetBoundingBox()
				m.at = cf.Position + Vector3.new(0, size.Y / 2 + Config.MARKER_LIFT, 0)
			end
		elseif m.entry then
			-- Places are named on the map only (brother A 2026-12-09). In the world a place gets a marker only while a
			-- missing person waits there: a yellow ❗ (the quest).
			local who = wanted[m.entry.Name]
			m.active = who ~= nil
			m.who = who
			if who then
				set(m.label, "Text", "❗")
				set(m.badge, "BackgroundColor3", Color3.fromRGB(255, 196, 40))
				local c = (Places.TownOf(raft) or origin) + Places.Offset(m.entry.Bearing, m.entry.Distance)
				m.at = Vector3.new(c.X, topOf(m.entry.Name) + Config.MARKER_LIFT, c.Z)
			end
		else
			m.at = Vector3.new(origin.X, Config.RAFT_DECK_Y + Config.MARKER_HOME_LIFT, origin.Z)
		end
	end
end)

RunService.RenderStepped:Connect(function()
	local cam = workspace.CurrentCamera
	if hidden or not cam then
		for _, m in markers do
			set(m.gui, "Visible", false)
		end
		return
	end
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	local me = if root and root:IsA("BasePart") then root.Position else cam.CFrame.Position
	local vp = cam.ViewportSize
	local short = vp.Y < UI.ShortHeight
	-- Markers that land on top of each other stack upward instead (brother A's phone screenshot: Nurse June's
	-- marker over the skull and the gull's words). Nearest first keeps its spot.
	local shown: { { m: Marker, x: number, y: number, d: number } } = {}
	for _, m in markers do
		if m.active == false then
			set(m.gui, "Visible", false)
			continue
		end
		local d = (Vector3.new(m.at.X, 0, m.at.Z) - Vector3.new(me.X, 0, me.Z)).Magnitude
		local p, onScreen = cam:WorldToViewportPoint(m.at)
		local vis = onScreen and d > m.radius
		set(m.gui, "Visible", vis)
		if vis then
			table.insert(shown, { m = m, x = p.X, y = p.Y, d = d })
		end
	end
	table.sort(shown, function(a, b)
		return a.d < b.d
	end)
	local placed: { Vector2 } = {}
	local W, H = SIZE + 110, SIZE + 4 -- the icon and its "name 120m" words beside it
	for _, s in shown do
		local x, y = s.x, s.y
		for _ = 1, 6 do
			local hit = false
			for _, q in placed do
				if math.abs(q.X - x) < W and math.abs(q.Y - y) < H then
					y = q.Y - H
					hit = true
				end
			end
			if not hit then
				break
			end
		end
		table.insert(placed, Vector2.new(x, y))
		local m = s.m
		set(m.gui, "Position", UDim2.fromOffset(math.floor(x + 0.5), math.floor(y + 0.5)))
		-- Phone layout pass (brother A 2026-12-12: markers stacked over the HUD and the player): smaller on a short
		-- screen; over the player (the middle of the view) or a HUD piece a marker fades (it also draws under the HUD).
		local mm = m :: any
		local scale = mm.scale :: UIScale?
		if not scale then
			local made = Instance.new("UIScale")
			made.Parent = m.gui
			mm.scale = made
			scale = made
			local fades = {}
			for _, d in m.gui:GetDescendants() do
				if d:IsA("GuiObject") then
					table.insert(fades, { d, "BackgroundTransparency", d.BackgroundTransparency })
				end
				if d:IsA("TextLabel") then
					table.insert(fades, { d, "TextTransparency", d.TextTransparency })
					table.insert(fades, { d, "TextStrokeTransparency", d.TextStrokeTransparency })
				elseif d:IsA("ImageLabel") then
					table.insert(fades, { d, "ImageTransparency", d.ImageTransparency })
				elseif d:IsA("UIStroke") then
					table.insert(fades, { d, "Transparency", d.Transparency })
				end
			end
			mm.fades = fades
		end
		local centre = HudZones.CentreFade(x, y, vp)
		local fade = math.max(centre * (1 - UI.CentreFade.Low), if HudZones.Hit(x, y, 0) then UI.HudFade else 0)
		fade = math.floor(fade * 20 + 0.5) / 20 -- write only when it really changes
		set(scale :: UIScale, "Scale", (if short then UI.MarkerScaleShort else 1) * (1 - 0.3 * centre))
		if mm.fade ~= fade then
			mm.fade = fade
			for _, f in mm.fades do
				local base = f[3] :: number
				(f[1] :: any)[f[2]] = base + (1 - base) * fade
			end
		end
		set(m.gui, "ZIndex", 1000 - math.floor(math.min(s.d, 999))) -- near markers on top
		local metres = math.floor(s.d + 0.5)
		if (m :: any).lastMetres ~= metres or (m :: any).lastWho ~= m.who then
			(m :: any).lastMetres, (m :: any).lastWho = metres, m.who
			m.dist.Text = if m.who then `{m.who} {metres}m` else `{metres}m`
		end
	end
	if screen:GetAttribute("HomeShown") ~= home.gui.Visible then
		screen:SetAttribute("HomeShown", home.gui.Visible) -- for tests
	end
end)
