--!strict
-- Captain Lou's swap boat (story.md "Captain Lou"; brother A 2026-12-10: "shops shouldn't be from missing NPCs ...
-- shops should have way more and better UI based on story theme"). Every raft gets the shrimp boat *Miss Sunny*
-- moored Config.TRADER_BOAT_OFFSET from its core: a white hull with a red stripe, a cabin, outrigger booms with green
-- nets, crates with price tags, a chalkboard "SWAP SHOP" and Lou behind the counter. His one prompt "Shop" opens the
-- shop (Remotes.Shop "Open"; CampService does the buying and checks you are within TRADER_DISTANCE of a trader).
-- Models: workspace.Traders["Trader_<raft>"], the NPC is named "Trader". Removed with the raft.
-- Look: when the place has a Studio AI shrimp boat (MapTemplates model tagged "BoatLook", attribute Kind = "Trader",
-- optional Yaw degrees), it is the hull, cabin and booms; those plain parts hide (the deck still holds Lou up) and the
-- counter, crates, chalkboard, tyres, step and lamp stay.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local CollectionService = game:GetService("CollectionService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local ActorService = require(script.Parent:WaitForChild("ActorService"))

local TraderService = {}

local folder: Folder
local boats: { [Model]: Model } = {}

local function part(parent: Instance, name: string, size: Vector3, cf: CFrame, color: Color3, material: Enum.Material?): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = material or Enum.Material.SmoothPlastic
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = parent
	return p
end

local function sign(p: BasePart, face: Enum.NormalId, text: string, color: Color3, font: Enum.Font, back: Color3?)
	local g = Instance.new("SurfaceGui")
	g.Face = face
	g.PixelsPerStud = 40
	g.LightInfluence = 0.6
	g.Parent = p
	local l = Instance.new("TextLabel")
	l.Size = UDim2.fromScale(1, 1)
	l.BackgroundTransparency = if back then 0 else 1
	l.BackgroundColor3 = back or Color3.new()
	l.TextScaled = true
	l.Font = font
	l.TextColor3 = color
	l.Text = text
	l.Parent = g
end

local function build(raft: Model): Model?
	local ox, oz = raft:GetAttribute("OriginX"), raft:GetAttribute("OriginZ")
	if typeof(ox) ~= "number" or typeof(oz) ~= "number" then
		return nil
	end
	local surface = Config.RAFT_DECK_Y + Config.WATER_SURFACE_OFFSET
	local off = Config.TRADER_BOAT_OFFSET
	local at = Vector3.new(ox + off.X, surface, oz + off.Z)
	-- The boat lies side-on to the raft: its long side (Z) across the line to the raft, deck side facing it.
	local toRaft = Vector3.new(ox - at.X, 0, oz - at.Z).Unit
	local base = CFrame.lookAt(at, at + Vector3.new(toRaft.Z, 0, -toRaft.X)) -- forward = along the hull
	local m = Instance.new("Model")
	m.Name = `Trader_{raft.Name}`
	m:SetAttribute("RaftName", raft.Name)

	local WHITE = Color3.fromRGB(240, 238, 230)
	local RED = Color3.fromRGB(205, 55, 50)
	local WOOD = Color3.fromRGB(150, 105, 65)
	local deckY = 1.6
	-- Hull and deck.
	part(m, "Hull", Vector3.new(11, 4, 24), base * CFrame.new(0, -0.4, 0), WHITE)
	part(m, "Stripe", Vector3.new(11.2, 0.7, 24.2), base * CFrame.new(0, 0.6, 0), RED)
	local bow = Instance.new("WedgePart")
	bow.Name = "Bow"
	bow.Anchored = true
	bow.Size = Vector3.new(11, 4, 7)
	bow.CFrame = base * CFrame.new(0, -0.4, -15.5)
	bow.Color = WHITE
	bow.Material = Enum.Material.SmoothPlastic
	bow.Parent = m
	part(m, "Deck", Vector3.new(10.4, 0.4, 23.6), base * CFrame.new(0, deckY, 0), WOOD, Enum.Material.WoodPlanks)
	-- Name on the hull, both sides.
	local nameBoard = part(m, "Name", Vector3.new(11.3, 1.2, 9), base * CFrame.new(0, -0.6, -4), WHITE)
	nameBoard.CanCollide = false
	sign(nameBoard, Enum.NormalId.Right, "MISS SUNNY", Color3.fromRGB(30, 60, 120), Enum.Font.FredokaOne)
	sign(nameBoard, Enum.NormalId.Left, "MISS SUNNY", Color3.fromRGB(30, 60, 120), Enum.Font.FredokaOne)
	-- Cabin at the stern with windows and a blue roof.
	part(m, "Cabin", Vector3.new(8, 6, 7), base * CFrame.new(0, deckY + 3.2, 7.5), WHITE)
	part(m, "Roof", Vector3.new(9, 0.6, 8), base * CFrame.new(0, deckY + 6.5, 7.5), Color3.fromRGB(40, 110, 190))
	for _, x in { -4.05, 4.05 } do
		local w = part(m, "Window", Vector3.new(0.2, 1.8, 4.5), base * CFrame.new(x, deckY + 4.2, 7.5), Color3.fromRGB(150, 210, 240), Enum.Material.Glass)
		w.Transparency = 0.3
	end
	-- Mast and outrigger booms with green shrimp nets (the shrimp boat look).
	part(m, "Mast", Vector3.new(0.6, 12, 0.6), base * CFrame.new(0, deckY + 6, 1.5), Color3.fromRGB(200, 200, 205), Enum.Material.Metal)
	for _, s in { -1, 1 } do
		local boom = part(m, "Boom", Vector3.new(0.35, 0.35, 11), base * CFrame.new(s * 4.5, deckY + 9, 1.5) * CFrame.Angles(0, math.rad(90), 0) * CFrame.Angles(math.rad(s * 25), 0, 0), Color3.fromRGB(200, 200, 205), Enum.Material.Metal)
		boom.CanCollide = false
		local net = part(m, "ShrimpNet", Vector3.new(0.2, 5, 4), base * CFrame.new(s * 8.5, deckY + 4.5, 1.5), Color3.fromRGB(70, 150, 90), Enum.Material.Fabric)
		net.CanCollide = false
		net.Transparency = 0.25
		for _, face in { Enum.NormalId.Left, Enum.NormalId.Right } do
			local d = Instance.new("Decal")
			d.Texture = "rbxassetid://13537433913"
			d.Face = face
			d.Color3 = Color3.fromRGB(30, 80, 40)
			d.Parent = net
		end
	end
	-- Shop counter on the raft side, crates with price tags, a chalkboard menu.
	local side = 3.2 -- toward the raft is +X in boat space
	part(m, "Counter", Vector3.new(1.6, 2.6, 8), base * CFrame.new(side, deckY + 1.5, -3), WOOD, Enum.Material.WoodPlanks)
	local crateColors = { Color3.fromRGB(196, 140, 80), Color3.fromRGB(170, 120, 70), Color3.fromRGB(205, 160, 95) }
	local items = { "🌲", "🔥", "💊", "🧶" }
	for i = 1, 4 do
		local c = part(m, "Crate", Vector3.new(2, 2, 2), base * CFrame.new(-2.6, deckY + 1.2, -9 + i * 2.6) * CFrame.Angles(0, math.rad(i * 9), 0), crateColors[i % 3 + 1], Enum.Material.WoodPlanks)
		local tag = part(m, "PriceTag", Vector3.new(0.1, 0.8, 1.1), c.CFrame * CFrame.new(1.06, 0.2, 0), Color3.fromRGB(235, 210, 160), Enum.Material.Cardboard)
		tag.CanCollide = false
		sign(tag, Enum.NormalId.Right, items[i], Color3.new(1, 1, 1), Enum.Font.FredokaOne)
	end
	local board = part(m, "Chalkboard", Vector3.new(0.3, 3.4, 5), base * CFrame.new(side + 0.9, deckY + 4.6, -3), Color3.fromRGB(30, 45, 35), Enum.Material.Slate)
	part(m, "BoardFrame", Vector3.new(0.25, 3.8, 5.4), board.CFrame * CFrame.new(-0.05, 0, 0), WOOD, Enum.Material.Wood)
	sign(board, Enum.NormalId.Right, "SWAP SHOP\n💰 coins only", Color3.fromRGB(245, 245, 235), Enum.Font.PermanentMarker)
	-- A bumper of tyres on the raft side, and a step up from the water.
	for i = -1, 1 do
		local tyre = part(m, "Tyre", Vector3.new(0.9, 2, 2), base * CFrame.new(5.8, 0.3, i * 6) * CFrame.Angles(0, 0, 0), Color3.fromRGB(35, 35, 38))
		tyre.Shape = Enum.PartType.Cylinder
		tyre.CanCollide = false
	end
	part(m, "Step", Vector3.new(2.4, 0.5, 4), base * CFrame.new(6.4, 0.1, -3), WOOD, Enum.Material.WoodPlanks)
	-- Warm cabin light at night.
	local lamp = part(m, "Lamp", Vector3.new(0.6, 0.6, 0.6), base * CFrame.new(side, deckY + 6.8, -3), Color3.fromRGB(255, 220, 150), Enum.Material.Neon)
	lamp.CanCollide = false
	local light = Instance.new("PointLight")
	light.Color = Color3.fromRGB(255, 200, 130)
	light.Range = 22
	light.Brightness = 1.4
	light.Parent = lamp

	-- Lou behind the counter, facing the raft.
	local npc = ActorService.Get("Captain Lou")
	if npc then
		npc.Name = "Trader"
		local root = npc:FindFirstChild("HumanoidRootPart") :: BasePart?
		if root then
			root.Anchored = true
		end
		local hum = npc:FindFirstChildOfClass("Humanoid")
		if hum then
			hum.DisplayName = "Captain Lou"
			hum.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.Viewer
			hum.NameDisplayDistance = 70
		end
		local _, size = npc:GetBoundingBox()
		local feet = (base * CFrame.new(side - 1.6, deckY + 0.2, -3)).Position
		local face = Vector3.new(ox, feet.Y, oz)
		npc:PivotTo(CFrame.lookAt(feet + Vector3.new(0, size.Y / 2, 0), face + Vector3.new(0, size.Y / 2, 0)))
		npc.Parent = m
		local prompt = Instance.new("ProximityPrompt")
		prompt.Name = "ShopPrompt"
		prompt.ActionText = "Shop"
		prompt.ObjectText = "Captain Lou"
		prompt.RequiresLineOfSight = false
		prompt.MaxActivationDistance = Config.TRADER_DISTANCE - 2
		prompt.Parent = root or npc
		prompt.Triggered:Connect(function(player: Player)
			local shop = ReplicatedStorage:FindFirstChild("Remotes") and ReplicatedStorage.Remotes:FindFirstChild("Shop") :: RemoteEvent?
			if shop then
				shop:FireClient(player, "Open", "Captain Lou")
			end
		end)
		-- A 🛒 over his head: you can see from the raft that he sells things.
		local tag = Instance.new("BillboardGui")
		tag.Name = "ShopSign"
		tag.Size = UDim2.fromOffset(52, 52)
		tag.StudsOffset = Vector3.new(0, 4.8, 0)
		tag.MaxDistance = 200
		tag.Parent = npc:FindFirstChild("Head") or root or npc
		local icon = Instance.new("TextLabel")
		icon.Size = UDim2.fromScale(1, 1)
		icon.BackgroundColor3 = Color3.fromRGB(255, 205, 70)
		icon.Text = "🛒"
		icon.TextScaled = true
		icon.Parent = tag
		Instance.new("UICorner", icon).CornerRadius = UDim.new(1, 0)
		local s = Instance.new("UIStroke")
		s.Thickness = 3
		s.Color = Color3.fromRGB(40, 30, 20)
		s.Parent = icon
	end
	-- The Studio AI boat, if the place has one: scaled to the hull's length, bottom at the hull's bottom.
	for _, look in CollectionService:GetTagged("BoatLook") do
		if look:GetAttribute("Kind") == "Trader" and look:IsDescendantOf(ReplicatedStorage) and look:IsA("Model") then
			local clone = look:Clone()
			for _, d in clone:GetDescendants() do
				if d:IsA("LuaSourceContainer") then
					d:Destroy()
				elseif d:IsA("BasePart") then
					d.Anchored = true
					d.CanCollide = false
					d.CanQuery = false
					d.CanTouch = false
				end
			end
			CollectionService:RemoveTag(clone, "BoatLook")
			local yaw = math.rad(tonumber(look:GetAttribute("Yaw")) or 0)
			local _, size = clone:GetBoundingBox()
			local long = if math.abs(math.sin(yaw)) > 0.7 then size.X else size.Z
			clone:ScaleTo(clone:GetScale() * Config.TRADER_LOOK_LENGTH / math.max(long, 0.1))
			local cf
			cf, size = clone:GetBoundingBox()
			clone:PivotTo(base * CFrame.new(0, -2.4 + size.Y / 2, 0) * CFrame.Angles(0, yaw, 0) * (cf:Inverse() * clone:GetPivot()))
			clone.Name = "Look"
			clone.Parent = m
			light.Brightness = 0.7 -- the mesh is brighter than the parts were: a softer lamp
			if npc and npc.Parent == m then
				npc:PivotTo(npc:GetPivot() + base.RightVector * 3) -- out of the mesh's cabin, under its awning
			end
			for _, name in { "Hull", "Stripe", "Bow", "Deck", "Name", "Cabin", "Roof", "Window", "Mast", "Boom", "ShrimpNet" } do
				for _, d in m:GetChildren() do
					if d.Name == name and d:IsA("BasePart") then
						d.Transparency = 1
						for _, g in d:GetChildren() do
							if g:IsA("Decal") or g:IsA("SurfaceGui") then
								g:Destroy()
							end
						end
						if name ~= "Deck" and name ~= "Hull" and name ~= "Bow" and name ~= "Cabin" then -- those stay solid: boats bump them
							d.CanCollide = false
						end
					end
				end
			end
			break
		end
	end
	m.Parent = folder
	return m
end

-- The trader a player stands near (CampService's buy check).
function TraderService.Near(player: Player): Model?
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root then
		return nil
	end
	for _, boat in boats do
		local npc = boat:FindFirstChild("Trader") :: Model?
		if npc and (npc:GetPivot().Position - root.Position).Magnitude <= Config.TRADER_DISTANCE then
			return npc
		end
	end
	return nil
end

function TraderService.Init()
	folder = Instance.new("Folder")
	folder.Name = "Traders"
	folder.Parent = workspace
end

function TraderService.Start()
	task.spawn(function()
		while true do
			local rafts = workspace:FindFirstChild("Rafts")
			for raft, boat in boats do
				if not raft.Parent then
					boat:Destroy()
					boats[raft] = nil
				end
			end
			for _, raft in if rafts then rafts:GetChildren() else {} do
				if raft:IsA("Model") and not boats[raft] and raft:GetAttribute("OriginX") ~= nil then
					local ok, boat = pcall(build, raft)
					if ok and boat then
						boats[raft] = boat
					elseif not ok then
						warn("TraderService:", boat)
						boats[raft] = Instance.new("Model") -- don't retry every 2 s
					end
				end
			end
			task.wait(2)
		end
	end)
	Players.PlayerRemoving:Connect(function() end)
end

return TraderService
