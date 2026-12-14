--!strict
-- Sunny Bay Outdoors (a/guns-2, A-AI 2026-12-14; boss: "a gun counter inside the town's outdoor sporting-goods store").
-- The town's hunting / fishing / camping store on Coastal Highway east of the gas station (docs/map.md §9 row
-- "Sunny Bay Outdoors"; Config.GUN_SHOP). Built here by code, one per crew town, at town centre +
-- Places.Offset(Bearing, Distance x MAP_SPREAD), front facing the town middle: a raised sales floor on a concrete
-- base (the store stood on a loading dock; the flood came up to its door), a ramp up out of the water, a big shopfront
-- sign, kayaks, a tent, rod racks, a bullseye range target, and at the back the gun counter: a glass case, the three
-- guns on the wall behind it and an honour jar ("LEAVE COINS · TAKE WHAT YOU NEED": the owner left before the water).
-- Its prompt "Guns" opens the shop panel on the "Guns" tab (Remotes.Shop "Open", "GunShop"); CampService does the
-- buying (TRADER_ITEMS with Shop = "GunShop") and checks you are within GUN_SHOP.BuyDistance of a counter (Near).
-- World: workspace.GunShops["<raft>_GunShop"] (attribute RaftName), Part "Counter" (prompt). Nothing in the shared place.
-- Public: GunShopService.Near(player): BasePart?  the counter you stand at, else nil

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Places = require(Shared:WaitForChild("Places"))
local GunLook = require(Shared:WaitForChild("GunLook"))

local GunShopService = {}

local S = Config.GUN_SHOP
local SURFACE = Config.RAFT_DECK_Y + Config.WATER_SURFACE_OFFSET
local V = Vector3.new
local folder: Folder
local built: { [Model]: Model } = {}

local CONCRETE = Color3.fromRGB(200, 196, 186)
local TAN = Color3.fromRGB(226, 200, 150)
local GREEN = Color3.fromRGB(46, 128, 84)
local WOOD = Color3.fromRGB(160, 112, 70)
local ORANGE = Color3.fromRGB(255, 132, 40)
local WHITE = Color3.fromRGB(245, 244, 238)
local RED = Color3.fromRGB(222, 64, 52)

local function part(parent: Instance, name: string, size: Vector3, cf: CFrame, color: Color3, material: Enum.Material?, solid: boolean?): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = material or Enum.Material.SmoothPlastic
	p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	if not solid then
		p.CanCollide, p.CanQuery, p.CanTouch = false, false, false
	end
	p.Parent = parent
	return p
end

local function paint(p: BasePart, face: Enum.NormalId, text: string, color: Color3, bg: Color3?, font: Enum.Font?)
	local g = Instance.new("SurfaceGui")
	g.Face = face
	g.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	g.PixelsPerStud = 20
	g.LightInfluence = 0.5
	g.MaxDistance = 260
	g.Parent = p
	local l = Instance.new("TextLabel")
	l.Size = UDim2.fromScale(1, 1)
	l.BackgroundTransparency = if bg then 0 else 1
	l.BackgroundColor3 = bg or Color3.new()
	l.Text = text
	l.TextScaled = true
	l.Font = font or Enum.Font.FredokaOne
	l.TextColor3 = color
	l.Parent = g
end

-- One of the shooters' looks (GunLook) hung on the wall: its welded parts laid out and anchored.
local function display(parent: Instance, name: string, cf: CFrame)
	local grip = GunLook.Build(name)
	grip.CFrame = cf
	for _, d in grip:GetDescendants() do
		if d:IsA("Weld") and d.Part0 == grip and d.Part1 then
			local p = d.Part1 :: BasePart
			p.CFrame = cf * d.C0
			p.Anchored = true
			d:Destroy()
		end
	end
	grip.Anchored = true
	local m = Instance.new("Model")
	m.Name = "Display_" .. name
	for _, d in grip:GetDescendants() do
		if d:IsA("BasePart") then
			d.Parent = m
		end
	end
	grip.Parent = m
	m.Parent = parent
end

local function build(raft: Model)
	if built[raft] or not raft.Parent or not S.Enabled then
		return
	end
	local town = Places.TownOf(raft)
	if not town then
		return
	end
	local at = town + Places.Offset(S.Bearing, S.Distance * Config.MAP_SPREAD)
	local middle = V(town.X, SURFACE, town.Z)
	local floorY = SURFACE + S.FloorY
	-- -Z of base = the shopfront, facing the town middle
	local base = CFrame.lookAt(V(at.X, floorY, at.Z), middle + V(0, S.FloorY, 0))
	local function at_(x: number, y: number, z: number): CFrame
		return base * CFrame.new(x, y, z)
	end
	local m = Instance.new("Model")
	m.Name = `{raft.Name}_GunShop`
	m:SetAttribute("RaftName", raft.Name)
	m:SetAttribute("Title", S.Title)
	m.ModelStreamingMode = Enum.ModelStreamingMode.Atomic

	local W, D, H = 40, 30, 13
	-- the concrete loading dock it stands on, its sales floor and a water stain
	part(m, "Base", V(W + 2, S.FloorY + 8, D + 2), at_(0, -(S.FloorY + 8) / 2, 0), CONCRETE, Enum.Material.Concrete, true)
	part(m, "Stain", V(W + 2.2, 1.4, D + 2.2), at_(0, -0.9, 0), Color3.fromRGB(150, 140, 120), Enum.Material.Concrete)
	part(m, "Floor", V(W, 0.4, D), at_(0, 0.2, 0), Color3.fromRGB(190, 160, 120), Enum.Material.WoodPlanks, true)
	-- walls: back, sides, the shopfront corners and a header over the open front
	part(m, "Back", V(W, H, 1), at_(0, H / 2, D / 2 - 0.5), TAN, Enum.Material.Plaster, true)
	part(m, "SideL", V(1, H, D), at_(-W / 2 + 0.5, H / 2, 0), TAN, Enum.Material.Plaster, true)
	part(m, "SideR", V(1, H, D), at_(W / 2 - 0.5, H / 2, 0), TAN, Enum.Material.Plaster, true)
	part(m, "FrontL", V(9, H, 1), at_(-W / 2 + 4.5, H / 2, -D / 2 + 0.5), TAN, Enum.Material.Plaster, true)
	part(m, "FrontR", V(9, H, 1), at_(W / 2 - 4.5, H / 2, -D / 2 + 0.5), TAN, Enum.Material.Plaster, true)
	part(m, "Header", V(W, 3.5, 1), at_(0, H - 1.75, -D / 2 + 0.5), TAN, Enum.Material.Plaster, true)
	part(m, "Roof", V(W + 2, 1, D + 2), at_(0, H + 0.5, 0), GREEN, Enum.Material.Metal, true)
	part(m, "Parapet", V(W + 2, 1.6, 0.6), at_(0, H + 1.8, -D / 2 - 0.7), WHITE, Enum.Material.SmoothPlastic)
	-- the big sign over the door (no brand names) and a smaller one under it
	local sign = part(m, "Sign", V(30, 5, 0.6), at_(0, H + 4.5, -D / 2 - 0.8), GREEN, Enum.Material.SmoothPlastic)
	paint(sign, Enum.NormalId.Front, S.Title:upper(), WHITE, GREEN)
	local sub = part(m, "SubSign", V(18, 1.6, 0.4), at_(0, H - 1.6, -D / 2 - 0.2), WHITE, Enum.Material.SmoothPlastic)
	paint(sub, Enum.NormalId.Front, "HUNT · FISH · CAMP", GREEN, WHITE)
	-- awning stripes over the open front
	for i = -2, 2 do
		part(m, "Awning", V(4.4, 0.3, 4), at_(i * 4.4, H - 3.8, -D / 2 - 2) * CFrame.Angles(math.rad(-18), 0, 0),
			if i % 2 == 0 then GREEN else WHITE, Enum.Material.Fabric)
	end
	-- a ramp up out of the water to the door (the high end at +Z, at the floor)
	local rampH = S.FloorY + 3
	local ramp = Instance.new("WedgePart")
	ramp.Name = "Ramp"
	ramp.Anchored = true
	ramp.Size = V(10, rampH, 16)
	ramp.CFrame = at_(0, 0.4 - rampH / 2, -D / 2 - 1 - 8)
	ramp.Color = CONCRETE
	ramp.Material = Enum.Material.Concrete
	ramp.Parent = m

	-- inside: the gun counter at the back (glass case on a wood base) with the honour jar
	local counter = part(m, "Counter", V(16, 3.2, 3), at_(0, 1.6 + 0.4, D / 2 - 6), WOOD, Enum.Material.Wood, true)
	part(m, "Case", V(15.4, 1.2, 2.6), at_(0, 3.6 + 0.4 + 0.6, D / 2 - 6), Color3.fromRGB(190, 230, 255), Enum.Material.Glass).Transparency = 0.5
	local jar = part(m, "Jar", V(1, 1.4, 1), at_(5.5, 4.6 + 0.4 + 0.7, D / 2 - 6), Color3.fromRGB(220, 240, 255), Enum.Material.Glass)
	jar.Shape = Enum.PartType.Cylinder
	jar.CFrame = jar.CFrame * CFrame.Angles(0, 0, math.rad(90))
	jar.Transparency = 0.3
	part(m, "Coins", V(0.6, 0.9, 0.9), jar.CFrame * CFrame.new(-0.25, 0, 0), Color3.fromRGB(255, 205, 60), Enum.Material.Metal).Shape = Enum.PartType.Cylinder
	local note = part(m, "Note", V(3.4, 1.8, 0.1), at_(0, 2.2, D / 2 - 7.56), WHITE, Enum.Material.SmoothPlastic)
	paint(note, Enum.NormalId.Front, "LEAVE COINS\nTAKE WHAT YOU NEED", Color3.fromRGB(40, 40, 60), WHITE, Enum.Font.PermanentMarker)
	-- the wall behind it: a green pegboard with the three guns for sale and a "GUNS" board
	part(m, "Pegboard", V(20, 7, 0.3), at_(0, 6.5, D / 2 - 1.2), Color3.fromRGB(70, 110, 80), Enum.Material.Wood)
	local board = part(m, "GunsBoard", V(8, 1.6, 0.3), at_(0, 10.8, D / 2 - 1.2), RED, Enum.Material.SmoothPlastic)
	paint(board, Enum.NormalId.Front, "🔫 GUN COUNTER", WHITE, RED)
	local face = CFrame.Angles(0, math.rad(90), 0) -- a gun's -Z along the wall
	display(m, "Pistol", at_(-6, 6.5, D / 2 - 1.6) * face)
	display(m, "PumpShotgun", at_(0.8, 8.3, D / 2 - 1.6) * face)
	display(m, "ScopedRifle", at_(1.5, 5, D / 2 - 1.6) * face)
	-- the ammo on the glass case (a/guns-3): a box of brass rounds and a box of red shells, open, rounds standing up
	local AL = Config.GUNS.AmmoLook
	for b, look in { { x = -6, box = AL.Dark, round = AL.Brass, h = 0.5 }, { x = -3.6, box = AL.Shell, round = AL.Shell, h = 0.7 } } do
		local top = 5.2 -- the glass case top
		part(m, "AmmoBox", V(1.6, 0.4, 1), at_(look.x, top + 0.2, D / 2 - 6), look.box, Enum.Material.SmoothPlastic)
		for i = 0, 3 do
			local r = part(m, "AmmoRound", V(look.h, 0.18, 0.18), at_(look.x - 0.5 + i * 0.33, top + 0.4 + look.h / 2, D / 2 - 6) * CFrame.Angles(0, 0, math.rad(90)),
				look.round, if b == 1 then Enum.Material.Metal else Enum.Material.SmoothPlastic)
			r.Shape = Enum.PartType.Cylinder
		end
	end
	-- the store round it: kayaks on the left wall, a tent, rod racks, a cooler, a bullseye target
	for i = 0, 1 do
		local k = part(m, "Kayak", V(11, 1.2, 1.2), at_(-W / 2 + 1.8, 4 + i * 2.2, -2) * CFrame.Angles(0, math.rad(90), 0),
			if i == 0 then ORANGE else Color3.fromRGB(60, 170, 220), Enum.Material.SmoothPlastic)
		k.Shape = Enum.PartType.Cylinder
	end
	local tentL = Instance.new("WedgePart")
	tentL.Name = "Tent"
	tentL.Anchored, tentL.CanCollide = true, false
	tentL.Size = V(6, 4, 3)
	tentL.CFrame = at_(-10, 2.4, 4) * CFrame.Angles(0, math.rad(-90), 0)
	tentL.Color = Color3.fromRGB(255, 190, 50)
	tentL.Material = Enum.Material.Fabric
	tentL.Parent = m
	local tentR = tentL:Clone()
	tentR.CFrame = at_(-10, 2.4, 1) * CFrame.Angles(0, math.rad(90), 0)
	tentR.Parent = m
	for i = 0, 3 do
		part(m, "Rod", V(0.15, 8, 0.15), at_(W / 2 - 1.6, 4.4, -8 + i * 1.4) * CFrame.Angles(0, 0, math.rad(-8)), Color3.fromRGB(40, 40, 50), Enum.Material.Metal)
	end
	part(m, "RodRack", V(1, 0.6, 7), at_(W / 2 - 1.4, 1, -6), WOOD, Enum.Material.Wood)
	part(m, "Cooler", V(3, 2, 2), at_(W / 2 - 3, 1.4, 5), Color3.fromRGB(240, 60, 60), Enum.Material.SmoothPlastic, true)
	part(m, "CoolerLid", V(3.1, 0.4, 2.1), at_(W / 2 - 3, 2.6, 5), WHITE, Enum.Material.SmoothPlastic)
	for i, c in { RED, WHITE, RED, WHITE } do
		local r = part(m, "Target", V(0.2 + i * 0.05, 4.8 - (i - 1) * 1.1, 4.8 - (i - 1) * 1.1), at_(W / 2 - 1.1 - i * 0.05, 7.5, 9), c, Enum.Material.SmoothPlastic)
		r.Shape = Enum.PartType.Cylinder
	end
	-- light inside, a ceiling lamp
	local lamp = part(m, "Lamp", V(6, 0.4, 1.2), at_(0, H - 0.3, 2), Color3.fromRGB(255, 245, 210), Enum.Material.Neon)
	local light = Instance.new("PointLight")
	light.Range = 30
	light.Brightness = 1.4
	light.Color = Color3.fromRGB(255, 236, 200)
	light.Shadows = false
	light.Parent = lamp

	-- the counter's prompt opens the shop on the Guns tab
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "ShopPrompt"
	prompt.ActionText = "Guns"
	prompt.ObjectText = "Gun Counter"
	prompt.RequiresLineOfSight = false
	prompt.MaxActivationDistance = S.BuyDistance - 2
	prompt.Parent = counter
	prompt.Triggered:Connect(function(player: Player)
		local shop = ReplicatedStorage:FindFirstChild("Remotes") and ReplicatedStorage.Remotes:FindFirstChild("Shop") :: RemoteEvent?
		if shop then
			shop:FireClient(player, "Open", "GunShop")
		end
	end)
	-- a 🔫 over the store: you can see from the raft that guns are sold there
	local tag = Instance.new("BillboardGui")
	tag.Name = "ShopSign"
	tag.Size = UDim2.fromOffset(56, 56)
	tag.StudsOffset = V(0, 6, 0)
	tag.MaxDistance = 400
	tag.AlwaysOnTop = false
	tag.Parent = sign
	local icon = Instance.new("TextLabel")
	icon.Size = UDim2.fromScale(1, 1)
	icon.BackgroundTransparency = 1
	icon.TextScaled = true
	icon.Text = "🔫"
	icon.Parent = tag

	m.PrimaryPart = counter
	m.Parent = folder
	built[raft] = m
end

local function clear(raft: Model)
	local m = built[raft]
	if m then
		m:Destroy()
	end
	built[raft] = nil
end

function GunShopService.Near(player: Player): BasePart?
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root then
		return nil
	end
	for _, m in built do
		local c = m:FindFirstChild("Counter")
		if c and c:IsA("BasePart") and (c.Position - root.Position).Magnitude <= S.BuyDistance then
			return c
		end
	end
	return nil
end

function GunShopService.Init()
	folder = Instance.new("Folder")
	folder.Name = "GunShops"
	folder.Parent = workspace
end

function GunShopService.Start()
	local rafts = workspace:WaitForChild("Rafts")
	local function onRaft(raft: Instance)
		if not raft:IsA("Model") then
			return
		end
		task.delay(2, build, raft)
		raft:GetPropertyChangedSignal("Name"):Connect(function()
			local m = built[raft]
			if m then
				m:SetAttribute("RaftName", raft.Name)
			end
		end)
		raft:GetAttributeChangedSignal("TownX"):Connect(function()
			clear(raft)
			task.delay(0.5, build, raft)
		end)
		raft.AncestryChanged:Connect(function()
			if not raft.Parent then
				clear(raft)
			end
		end)
	end
	rafts.ChildAdded:Connect(onRaft)
	for _, r in rafts:GetChildren() do
		onRaft(r)
	end
end

return GunShopService
