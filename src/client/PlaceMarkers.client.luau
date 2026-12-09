--!strict
-- Place markers (brother A 2026-12-09: "logos also visible above biome like home logo over raft", "visible no matter
-- the distance, also next to logo the distance from it"). A round icon floats high over every place of the town
-- (Places.luau, Config.ACT1_PLACES) and a house icon over your crew's raft, always on top and at any distance, with
-- the distance next to it. A marker hides when you are at that place, and during cutscenes.
-- Display only: nothing here is sent to the server. Tunables: Config "-- Place markers" (MARKER_*).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Places = require(Shared:WaitForChild("Places"))

if not Config.MARKERS_ENABLED then
	return
end

local player = Players.LocalPlayer
local rafts = workspace:WaitForChild("Rafts")
local WHITE = Color3.fromRGB(255, 255, 255)
local SIZE: number = Config.MARKER_SIZE

type Marker = { at: Vector3, gui: Frame, dist: TextLabel, radius: number, entry: Places.Entry?, label: TextLabel, badge: Frame, icon: string }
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
	local m = { at = Vector3.zero, gui = gui, dist = dist, radius = radius, entry = entry, label = label, badge = badge, icon = icon }
	table.insert(markers, m)
	return m
end

for _, entry in Places.List() do
	make(entry.Name, entry.Icon, Color3.fromRGB(40, 150, 230), Places.Radius(entry), entry)
end
local home = make("Home", Config.MARKER_HOME_ICON, Color3.fromRGB(255, 150, 40), Config.MARKER_HOME_HIDE, nil)

-- The crew raft and its origin (same rule as Compass / PlacesView).
local function crewRaft(): Model?
	local leaderId = player:GetAttribute("CrewLeaderId")
	local raft = (if typeof(leaderId) == "number" then rafts:FindFirstChild(`Raft_{leaderId}`) else nil)
		or rafts:FindFirstChild(`Raft_{player.UserId}`)
	return if raft and raft:IsA("Model") then raft else nil
end

local function topOf(name: string): number
	local view = workspace:FindFirstChild("TownView")
	local model = view and view:FindFirstChild(name)
	if model and model:IsA("Model") and #model:GetChildren() > 0 then
		local cf, size = model:GetBoundingBox()
		return cf.Position.Y + size.Y / 2
	end
	return Config.MARKER_DEFAULT_TOP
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
	for _, m in markers do
		if m.entry then
			-- Not found yet this run: grey ❓ (DiscoveryService sets Found_<Name> on the crew raft).
			local known = raft ~= nil and raft:GetAttribute("Found_" .. m.entry.Name) == true
			m.label.Text = if known then m.icon else "❓"
			m.badge.BackgroundColor3 = if known then Color3.fromRGB(40, 150, 230) else Color3.fromRGB(120, 130, 140)
			local c = origin + Places.Offset(m.entry.Bearing, m.entry.Distance)
			m.at = Vector3.new(c.X, topOf(m.entry.Name) + Config.MARKER_LIFT, c.Z)
		else
			m.at = Vector3.new(origin.X, Config.RAFT_DECK_Y + Config.MARKER_HOME_LIFT, origin.Z)
		end
	end
end)

RunService.RenderStepped:Connect(function()
	local cam = workspace.CurrentCamera
	if hidden or not cam then
		for _, m in markers do
			m.gui.Visible = false
		end
		return
	end
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	local me = if root and root:IsA("BasePart") then root.Position else cam.CFrame.Position
	for _, m in markers do
		local d = (Vector3.new(m.at.X, 0, m.at.Z) - Vector3.new(me.X, 0, me.Z)).Magnitude
		local p, onScreen = cam:WorldToViewportPoint(m.at)
		m.gui.Visible = onScreen and d > m.radius
		if m.gui.Visible then
			m.gui.Position = UDim2.fromOffset(p.X, p.Y)
			m.gui.ZIndex = 1000 - math.floor(math.min(d, 999)) -- near markers on top
			m.dist.Text = `{math.floor(d + 0.5)}m`
		end
	end
	screen:SetAttribute("HomeShown", home.gui.Visible) -- for tests
end)
