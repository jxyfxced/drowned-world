--!strict
-- Mini map (brother A 2026-12-11: "a mini map available to find", "mini map goes far top right", "mini map activates
-- the full in game map w discovered and undiscovered like popular games"): a round map in the top-right corner that turns
-- with your view (what is ahead of you is up), so you can find your way and find places.
--   You: the gold arrow in the middle. Your raft: the house. Crewmates: green dots.
--   Places (Places.luau): same rules as the compass bar: found or spotted places show their icon, the nearest few you
--   have not found show ❓ (Config.COMPASS_UNKNOWN_SHOWN). Further than MINIMAP.Range sits on the edge.
-- Tap it (or press M) for the big map: the whole town, north up, every place (its grey shape until found, then its
-- name too). Tap again or X.
-- City drawing (brother A 2026-12-12, MapDraw + CityData): both maps draw the city under the icons: faint roads,
-- pastel building footprints, the town's shallow water, district names on the big map, and a found place's own
-- drawn shape. Both are straight (studs map evenly), so the drawing lines up with the icons.
-- Place shapes (a/map-shapes, boss 2026-12-13: "map locations like the shape of the biome/location, already in grey
-- until finding it"): every place's real shape is on both maps from the start. Not found: a grey silhouette, no icon,
-- no name. Spotted through binoculars (raft "Spotted_<Place>"): the grey silhouette in a bright dashed ring plus a small
-- ❓. Found (raft "Found_<Place>", DiscoveryService): its own colours, its icon and name. A place past the map's edge
-- still shows its badge on the rim, so you know which way to go. Grey = not found yet, never locked.
-- Display only: nothing is sent to the server. Tunables: Config.MINIMAP.
-- Pins (A-AI 2026-12-11): any BasePart tagged "MapPin" (CollectionService) shows as a red badge with its "Icon"
-- attribute, on both maps, when its "RaftName" attribute is your crew raft's name (or ""). Used by the raider nest.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Places = require(Shared:WaitForChild("Places"))
local HomeIcon = require(script.Parent:WaitForChild("HomeIcon"))
local MapDraw = require(script.Parent:WaitForChild("MapDraw"))
local CityData = require(script.Parent:WaitForChild("CityData"))

local C = (Config :: any).MINIMAP
if not C or not C.Enabled then
	return
end

local player = Players.LocalPlayer
local rafts = workspace:WaitForChild("Rafts")

local WHITE = Color3.fromRGB(255, 255, 255)
local SEA = Color3.fromRGB(40, 140, 200)
local KNOWN = Color3.fromRGB(40, 150, 230)
local UNKNOWN = Color3.fromRGB(120, 130, 140)
local GOLD = Color3.fromRGB(255, 190, 40)

local function set(obj: Instance, prop: string, value: any)
	if (obj :: any)[prop] ~= value then
		(obj :: any)[prop] = value
	end
end

local function round(f: GuiObject)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(1, 0)
	c.Parent = f
end

local gui = Instance.new("ScreenGui")
gui.Name = "Minimap"
gui.ResetOnSpawn = false
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling -- icons draw over their own map (Global put them under it)
gui.DisplayOrder = 7
gui.Parent = player:WaitForChild("PlayerGui")

-- A round sea map. `size` is a share of the screen height.
type Map = { frame: TextButton, icons: Frame, pivot: Frame, city: Frame }
local function makeMap(name: string, anchor: Vector2, pos: UDim2, size: number, arrow: number): Map
	local f = Instance.new("TextButton")
	f.Name = name
	f.Text = ""
	f.AutoButtonColor = false
	f.AnchorPoint = anchor
	f.Position = pos
	f.SizeConstraint = Enum.SizeConstraint.RelativeYY
	f.Size = UDim2.fromScale(size, size)
	f.BackgroundColor3 = SEA
	f.BackgroundTransparency = 0.15
	f.Parent = gui
	round(f)
	local g = Instance.new("UIGradient")
	g.Rotation = 90
	g.Color = ColorSequence.new(Color3.fromRGB(110, 200, 240), Color3.fromRGB(30, 110, 180))
	g.Parent = f
	local rim = Instance.new("UIStroke")
	rim.Color = WHITE
	rim.Thickness = 3
	rim.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	rim.Parent = f
	-- The city (MapDraw) in a round CanvasGroup, so it clips to the circle even turned with your view.
	local clip = Instance.new("CanvasGroup")
	clip.Name = "City"
	clip.BackgroundTransparency = 1
	clip.Size = UDim2.fromScale(1, 1)
	clip.ZIndex = 1
	clip.Parent = f
	round(clip)
	local pivot = Instance.new("Frame")
	pivot.Name = "Pivot"
	pivot.BackgroundTransparency = 1
	pivot.AnchorPoint = Vector2.new(0.5, 0.5)
	pivot.Position = UDim2.fromScale(0.5, 0.5)
	pivot.Size = UDim2.fromScale(1, 1)
	pivot.Parent = clip
	local city = Instance.new("Frame")
	city.Name = "Canvas"
	city.BackgroundTransparency = 1
	city.AnchorPoint = Vector2.new(0.5, 0.5)
	city.Position = UDim2.fromScale(0.5, 0.5)
	city.Size = UDim2.fromScale(1, 1)
	city.Parent = pivot
	for _, r in { 0.5 } do -- one soft ring: half the range
		local ring = Instance.new("Frame")
		ring.AnchorPoint = Vector2.new(0.5, 0.5)
		ring.Position = UDim2.fromScale(0.5, 0.5)
		ring.Size = UDim2.fromScale(r, r)
		ring.BackgroundTransparency = 1
		ring.ZIndex = 2
		ring.Parent = f
		round(ring)
		local s = Instance.new("UIStroke")
		s.Color = WHITE
		s.Transparency = 0.7
		s.Parent = ring
	end
	local icons = Instance.new("Frame")
	icons.Name = "Icons"
	icons.BackgroundTransparency = 1
	icons.Size = UDim2.fromScale(1, 1)
	icons.ZIndex = 2
	icons.Parent = f
	local me = Instance.new("TextLabel") -- you: the gold arrow
	me.Name = "Me"
	me.AnchorPoint = Vector2.new(0.5, 0.5)
	me.Position = UDim2.fromScale(0.5, 0.5)
	me.Size = UDim2.fromScale(arrow, arrow)
	me.BackgroundTransparency = 1
	me.Text = "▲"
	me.TextScaled = true
	me.Font = Enum.Font.GothamBold
	me.TextColor3 = GOLD
	me.TextStrokeTransparency = 0.2
	me.ZIndex = 6
	me.Parent = f
	return { frame = f, icons = icons, pivot = pivot, city = city }
end

local mini = makeMap("Mini", Vector2.new(1, 0), UDim2.new(1, -C.Right, 0, C.Top), C.Size, 0.16)
-- Top-right corner, a fixed px size from the screen height (Config.MinimapPx; HudLayout/RunGoals line up with it).
mini.frame.SizeConstraint = Enum.SizeConstraint.RelativeXY
local function sizeMini()
	local cam = workspace.CurrentCamera
	local px = (Config :: any).MinimapPx(if cam then cam.ViewportSize.Y else 720)
	mini.frame.Size = UDim2.fromOffset(px, px)
end
sizeMini()
if workspace.CurrentCamera then
	workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(sizeMini)
end
local big = makeMap("Big", Vector2.new(0.5, 0.5), UDim2.fromScale(0.5, 0.52), C.BigSize, 0.06)
big.frame.Visible = false
big.frame.BackgroundTransparency = 0
for _, c in big.frame:GetChildren() do
	if c:IsA("Frame") and c.Name ~= "Icons" then
		c.Visible = false -- the half-range ring means nothing on the whole-town map
	end
end
local north = Instance.new("TextLabel") -- the N on the mini map's rim turns with the map
north.Name = "North"
north.AnchorPoint = Vector2.new(0.5, 0.5)
north.Size = UDim2.fromScale(0.2, 0.2)
north.BackgroundTransparency = 1
north.Text = "N"
north.Font = Enum.Font.FredokaOne
north.TextScaled = true
north.TextColor3 = Color3.fromRGB(226, 70, 60)
north.TextStrokeColor3 = WHITE
north.TextStrokeTransparency = 0
north.ZIndex = 5
north.Parent = mini.frame
local close = Instance.new("TextButton")
close.Name = "Close"
close.AnchorPoint = Vector2.new(1, 0)
close.Position = UDim2.fromScale(0.95, 0.02)
close.Size = UDim2.fromScale(0.1, 0.1)
close.Text = "X"
close.TextScaled = true
close.Font = Enum.Font.FredokaOne
close.TextColor3 = WHITE
close.BackgroundColor3 = Color3.fromRGB(220, 70, 60)
close.ZIndex = 8
close.Parent = big.frame
round(close)
local thumb = Instance.new("UISizeConstraint") -- a thumb-sized X on a phone (Config.UI_PHONE.CloseMinPx)
thumb.MinSize = Vector2.new(Config.UI_PHONE.CloseMinPx, Config.UI_PHONE.CloseMinPx)
thumb.Parent = close
local bigNorth = north:Clone()
bigNorth.Size = UDim2.fromScale(0.08, 0.08)
bigNorth.Position = UDim2.fromScale(0.5, 0.05)
bigNorth.Parent = big.frame

-- One icon per place, per map.
type Icon = { entry: Places.Entry?, badge: Frame, label: TextLabel, name: TextLabel? }
local function makeIcon(map: Map, entry: Places.Entry?, withName: boolean): Icon
	local size = if map == big then C.BigIconSize else C.IconSize
	local b = Instance.new("Frame")
	b.AnchorPoint = Vector2.new(0.5, 0.5)
	b.Size = UDim2.fromScale(size, size)
	b.BackgroundColor3 = KNOWN
	b.Visible = false
	b.ZIndex = 3
	b.Parent = map.icons
	round(b)
	local s = Instance.new("UIStroke")
	s.Color = WHITE
	s.Thickness = 1.5
	s.Parent = b
	local t = Instance.new("TextLabel")
	t.Size = UDim2.fromScale(0.8, 0.8)
	t.AnchorPoint = Vector2.new(0.5, 0.5)
	t.Position = UDim2.fromScale(0.5, 0.5)
	t.BackgroundTransparency = 1
	t.TextScaled = true
	t.Font = Enum.Font.GothamBold
	t.TextColor3 = WHITE
	t.Text = if entry then entry.Icon else ""
	t.ZIndex = 4
	t.Parent = b
	local name: TextLabel? = nil
	if withName and entry then
		local n = Instance.new("TextLabel")
		n.AnchorPoint = Vector2.new(0.5, 0)
		n.Position = UDim2.fromScale(0.5, 1.05)
		n.Size = UDim2.fromScale(3.4, 0.6)
		n.BackgroundTransparency = 1
		n.TextScaled = true
		n.Font = Enum.Font.FredokaOne
		n.TextColor3 = WHITE
		n.TextStrokeTransparency = 0.2
		n.Text = entry.Title
		n.ZIndex = 4
		n.Parent = b
		name = n
	end
	if not entry then
		b.BackgroundColor3 = WHITE
		HomeIcon.Draw(b)
	end
	return { entry = entry, badge = b, label = t, name = name }
end

local miniIcons: { Icon } = {}
local bigIcons: { Icon } = {}
for _, entry in Places.MapList() do
	table.insert(miniIcons, makeIcon(mini, entry, false))
	table.insert(bigIcons, makeIcon(big, entry, true))
end
local miniHome = makeIcon(mini, nil, false)
local bigHome = makeIcon(big, nil, true)
table.insert(miniIcons, miniHome)
table.insert(bigIcons, bigHome)

-- Crewmates: small green dots (a few spare ones are made as needed).
local dots: { [Map]: { Frame } } = { [mini] = {}, [big] = {} }
local function dot(map: Map, i: number): Frame
	local list = dots[map]
	if not list[i] then
		local d = Instance.new("Frame")
		d.AnchorPoint = Vector2.new(0.5, 0.5)
		d.Size = UDim2.fromScale(0.07, 0.07)
		d.BackgroundColor3 = Color3.fromRGB(110, 230, 90)
		d.ZIndex = 5
		d.Parent = map.icons
		round(d)
		local s = Instance.new("UIStroke")
		s.Color = WHITE
		s.Parent = d
		list[i] = d
	end
	return list[i]
end

-- The crew raft and town (same rule as the compass and PlacesView).
local function myRaft(): Model?
	local leaderId = player:GetAttribute("CrewLeaderId")
	return ((if typeof(leaderId) == "number" then rafts:FindFirstChild(`Raft_{leaderId}`) else nil)
		or rafts:FindFirstChild(`Raft_{player.UserId}`)) :: Model?
end


-- What each place is right now: shown? known? where? (worked out every C.Slow seconds)
type State = { show: boolean, known: boolean, spotted: boolean, at: Vector3 }
local states: { [string]: State } = {}
local homeAt: Vector3? = nil
local townAt: Vector3? = nil
type Pin = { at: Vector3, icon: string }
local pins: { Pin } = {}
local pinIcons: { [Map]: { Icon } } = { [mini] = {}, [big] = {} }
local PIN_RED = Color3.fromRGB(220, 50, 50)

-- The city drawing on both maps (MapDraw), redrawn when the town moves or CityView builds again.
local drawnTown: Vector3? = nil
local drawnVersion = -1
local miniDrawn: MapDraw.Drawn? = nil
local bigDrawn: MapDraw.Drawn? = nil
local function redraw(town: Vector3)
	miniDrawn = MapDraw.Fill(mini.city, town, false)
	bigDrawn = MapDraw.Fill(big.city, town, true)
	drawnTown = town
	drawnVersion = CityData.version
	-- the big map shows the whole town; the mini map C.Range studs from you to 0.46 of its size
	big.city.Size = UDim2.fromScale(1, 1)
	local k = 2 * MapDraw.Extent() / C.Range * 0.46
	mini.city.Size = UDim2.fromScale(k, k)
end
CityData.Changed:Connect(function()
	drawnVersion = -1 -- picked up on the next slow update
end)

local function slowUpdate(me: Vector3)
	local raft = myRaft()
	local x = raft and raft:GetAttribute("OriginX")
	local z = raft and raft:GetAttribute("OriginZ")
	if not raft or typeof(x) ~= "number" or typeof(z) ~= "number" then
		homeAt = nil
		townAt = nil
		table.clear(states)
		table.clear(pins)
		return
	end
	local origin = Vector3.new(x, 0, z)
	table.clear(pins)
	for _, tagged in CollectionService:GetTagged("MapPin") do
		local owner = tagged:GetAttribute("RaftName")
		local icon = tagged:GetAttribute("Icon")
		if tagged:IsA("BasePart") and typeof(icon) == "string" and (owner == raft.Name or owner == "") then
			table.insert(pins, { at = tagged.Position, icon = icon })
		end
	end
	local town = Places.TownOf(raft) or origin
	homeAt = origin
	townAt = town
	if drawnVersion ~= CityData.version or not drawnTown or ((drawnTown :: Vector3) - town).Magnitude > 1 then
		redraw(town)
	end
	local unknown = {}
	for _, entry in Places.MapList() do
		local at = town + Places.Offset(entry.Bearing, entry.Distance)
		local found = raft:GetAttribute("Found_" .. entry.Name) == true
		local spotted = raft:GetAttribute("Spotted_" .. entry.Name) == true
		states[entry.Name] = { show = found or spotted, known = found, spotted = spotted and not found, at = at }
		-- the place's drawn shape: grey until found, a dashed ring round it once spotted (MapDraw)
		local look: MapDraw.PlaceState = if found then "found" elseif spotted then "spotted" else "unknown"
		if miniDrawn then
			MapDraw.SetPlace(miniDrawn, entry.Name, look)
		end
		if bigDrawn then
			MapDraw.SetPlace(bigDrawn, entry.Name, look)
		end
		if not found then
			table.insert(unknown, { name = entry.Name, d = (Vector3.new(at.X, 0, at.Z) - Vector3.new(me.X, 0, me.Z)).Magnitude })
		end
	end
	table.sort(unknown, function(a, b)
		return a.d < b.d
	end)
	for i = 1, math.min(Config.COMPASS_UNKNOWN_SHOWN, #unknown) do
		states[unknown[i].name].show = true
	end
end

-- Where a world point sits on a map: 0..1 from the corner, and whether it is past the edge.
--   mini map: centred on you, turned by your heading, straight (studs map evenly) out to C.Range at 0.46.
--   big map: the whole town, north up, centred on the town middle (MapDraw's canvas).
local function spot(map: Map, me: Vector3, at: Vector3, turn: number): (number, number, boolean)
	if map == big and townAt then
		local uv = MapDraw.UV(MapDraw.Grid(townAt :: Vector3, at))
		local off = uv - Vector2.new(0.5, 0.5)
		if off.Magnitude > 0.47 then
			off = off.Unit * 0.47
			return 0.5 + off.X, 0.5 + off.Y, true
		end
		return uv.X, uv.Y, false
	end
	local rel = Vector3.new(at.X - me.X, 0, at.Z - me.Z)
	local d = rel.Magnitude
	local a = math.rad((if d > 0.01 then Places.BearingOf(rel) else 0) - turn)
	local r = math.min(d / C.Range, 1) * 0.46
	return 0.5 + math.sin(a) * r, 0.5 - math.cos(a) * r, d > C.Range
end

local function place(map: Map, icon: Icon, me: Vector3, turn: number, show: boolean, at: Vector3?, known: boolean, spotted: boolean?)
	if not show or not at then
		set(icon.badge, "Visible", false)
		return
	end
	local px, py, edge = spot(map, me, at, turn)
	-- not found and on the map: its grey silhouette says it all (no icon); spotted adds a small ❓ on it
	if icon.entry and not known and not edge and not spotted then
		set(icon.badge, "Visible", false)
		return
	end
	set(icon.badge, "Visible", true)
	set(icon.badge, "Position", UDim2.fromScale(px, py))
	set(icon.badge, "BackgroundTransparency", if edge then 0.35 else 0)
	if icon.entry then
		-- not been there yet: its icon only, greyed, no name (brother A: "the undiscovered shows up from the icon")
		set(icon.label, "Text", if not known and spotted and not edge then "❓" else (icon.entry :: Places.Entry).Icon)
		set(icon.label, "TextTransparency", if known then 0 else 0.25)
		set(icon.badge, "BackgroundColor3", if known then KNOWN else UNKNOWN)
		if icon.name then
			set(icon.name, "Visible", known)
		end
		if map == big then
			-- found: a smaller pin standing on top of the place's drawn shape (MapDraw), its name above it
			local size = C.BigIconSize * (if known or (spotted and not edge) then (Config :: any).MAP_DRAW.FoundIconScale else 1)
			set(icon.badge, "Size", UDim2.fromScale(size, size))
			set(icon.badge, "AnchorPoint", if known then Vector2.new(0.5, 1.15) else Vector2.new(0.5, 0.5))
			if icon.name then
				set(icon.name, "AnchorPoint", if known then Vector2.new(0.5, 1) else Vector2.new(0.5, 0))
				set(icon.name, "Position", if known then UDim2.fromScale(0.5, -0.05) else UDim2.fromScale(0.5, 1.05))
			end
		end
	end
end

local function drawMap(map: Map, list: { Icon }, home: Icon, me: Vector3, turn: number)
	for _, icon in list do
		if icon ~= home and icon.entry then
			local st = states[icon.entry.Name]
			-- the big map shows every place (its icon until found): the whole town to go and find
			local show = st ~= nil and (st.show or map == big)
			place(map, icon, me, turn, show, st and st.at, st ~= nil and st.known, st ~= nil and st.spotted)
		end
	end
	local away = homeAt ~= nil and (Vector3.new((homeAt :: Vector3).X, 0, (homeAt :: Vector3).Z) - Vector3.new(me.X, 0, me.Z)).Magnitude > C.HomeHide
	place(map, home, me, turn, away or map == big, homeAt, true) -- the mini map hides it while you stand on your raft
	-- pins (MapPin): a red badge each
	local pool = pinIcons[map]
	for i, pin in pins do
		local icon = pool[i]
		if not icon then
			icon = makeIcon(map, nil, false)
			icon.badge.BackgroundColor3 = PIN_RED
			for _, c in icon.badge:GetChildren() do
				if c ~= icon.label and not c:IsA("UICorner") and not c:IsA("UIStroke") then
					c:Destroy() -- makeIcon(nil) draws the house: a pin only shows its icon
				end
			end
			icon.label.ZIndex = 6
			icon.badge.ZIndex = 5
			pool[i] = icon
		end
		set(icon.label, "Text", pin.icon)
		place(map, icon, me, turn, true, pin.at, true)
	end
	for i = #pins + 1, #pool do
		set(pool[i].badge, "Visible", false)
	end
	-- crewmates
	local n = 0
	local Crew = player:GetAttribute("CrewLeaderId")
	for _, other in Players:GetPlayers() do
		local r = other ~= player and other.Character and other.Character:FindFirstChild("HumanoidRootPart")
		if r and r:IsA("BasePart") and Crew ~= nil and other:GetAttribute("CrewLeaderId") == Crew then
			n += 1
			local px, py = spot(map, me, r.Position, turn)
			local d = dot(map, n)
			set(d, "Visible", true)
			set(d, "Position", UDim2.fromScale(px, py))
		end
	end
	for i = n + 1, #dots[map] do
		set(dots[map][i], "Visible", false)
	end
end

local bigOpen = false
local function setBig(open: boolean)
	bigOpen = open
	big.frame.Visible = open
end
mini.frame.Activated:Connect(function()
	setBig(not bigOpen)
end)
big.frame.Activated:Connect(function()
	setBig(false)
end)
close.Activated:Connect(function()
	setBig(false)
end)
-- Tap outside, B or Esc closes the big map; the HUD dims under it (UiTheme.Modal).
require(script.Parent:WaitForChild("UiTheme")).Modal(gui, big.frame, function()
	setBig(false)
end)
UserInputService.InputBegan:Connect(function(input, processed)
	if processed or input.KeyCode ~= Enum.KeyCode.M then
		return
	end
	if mini.frame.Visible then
		setBig(not bigOpen)
	end
end)

local bigArrow = big.frame:FindFirstChild("Me") :: TextLabel?
local lastSlow = -math.huge
local lastDraw = -math.huge
RunService.RenderStepped:Connect(function()
	local now = os.clock()
	local cam = workspace.CurrentCamera
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	-- At sea only: not on the Dock, not in a cutscene.
	local atSea = player:GetAttribute("InLobby") == false and player:GetAttribute("InCutscene") == nil and cam ~= nil
	set(mini.frame, "Visible", atSea)
	if not atSea then
		if bigOpen then
			setBig(false)
		end
		return
	end
	if now - lastDraw < C.Every then
		return
	end
	lastDraw = now
	local me = if root and root:IsA("BasePart") then root.Position else (cam :: Camera).CFrame.Position
	if now - lastSlow >= C.Slow then
		lastSlow = now
		slowUpdate(me)
	end
	local look = (cam :: Camera).CFrame.LookVector
	local flat = Vector3.new(look.X, 0, look.Z)
	local heading = if flat.Magnitude > 1e-4 then Places.BearingOf(flat.Unit) else 0
	-- the mini map's city: you in the middle, turned so what is ahead of you is up
	if townAt then
		local uv = MapDraw.UV(MapDraw.Grid(townAt :: Vector3, me))
		set(mini.city, "AnchorPoint", uv)
		set(mini.pivot, "Rotation", -math.floor(heading + 0.5))
	end
	drawMap(mini, miniIcons, miniHome, me, heading)
	-- the N on the rim: north is at -heading
	local a = math.rad(-heading)
	set(north, "Position", UDim2.fromScale(0.5 + math.sin(a) * 0.43, 0.5 - math.cos(a) * 0.43))
	if bigOpen then
		drawMap(big, bigIcons, bigHome, me, 0)
		if bigArrow then
			local px, py = spot(big, me, me, 0)
			set(bigArrow, "Position", UDim2.fromScale(px, py))
			set(bigArrow, "Rotation", math.floor(heading + 0.5))
		end
	end
end)
