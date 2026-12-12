--!strict
-- Raft life (5-day plan "raft life feels empty", A-AI 2026-12-10), client look only: nothing is sent to the server.
-- 1. Supply piles: the crew store (raft attributes Store_<Item>, SupplyBenchService) shows as real piles at the back of
--    the core floor, behind the Workbench: a plank stack, a heap of bottles, a scrap heap, rope coils. They grow as the
--    store fills (Config.RAFT_LIFE.PileStep per piece, PileMax at most); a new piece drops in with a little bounce.
-- 2. "+" spots: while you hold a floor piece (HudBus "Tool" = "Piece:<RAFT_PIECES kind>"), every empty spot next to
--    your raft glows green with a big "+" (the hits show where you can build). The server still checks each place.
--    Off by default (RAFT_LIFE.ShowAllBuildSpots, 2026-12-12): only the one spot you face shows (RaftBuild's ghost).
-- 3. Shiny loot: floating debris with attribute Shiny (DebrisService.SpawnShiny) gets a gold light beam, sparkles and
--    a ✨ marker, and a chime when it shows up near your raft. Swim closer and hook it.
-- All parts made here are local: CanCollide/CanQuery/CanTouch off, children of the server's parts (gone with them).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local HudBus = require(script.Parent:WaitForChild("HudBus"))
local Audio = require(script.Parent:WaitForChild("Audio"))

local player = Players.LocalPlayer
local rafts = workspace:WaitForChild("Rafts")
local L = Config.RAFT_LIFE
local CELL = Config.RAFT_CELL_SIZE

local function localPart(name: string, size: Vector3, color: Color3, material: Enum.Material, parent: Instance): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Size = size
	p.Color = color
	p.Material = material
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = parent
	return p
end

local function myRaft(): Model?
	local leaderId = player:GetAttribute("CrewLeaderId")
	local raft = (if typeof(leaderId) == "number" then rafts:FindFirstChild(`Raft_{leaderId}`) else nil)
		or rafts:FindFirstChild(`Raft_{player.UserId}`)
	if raft and raft:IsA("Model") then
		return raft
	end
	return nil
end

local function coreOf(raft: Model): BasePart?
	for _, child in raft:GetChildren() do
		if child:IsA("BasePart") and child:GetAttribute("PieceType") == "Core" then
			return child
		end
	end
	return nil
end

---------------------------------------------------------------------------------------------------------------------
-- 1. Supply piles
---------------------------------------------------------------------------------------------------------------------
-- Where each pile sits on the core's top (core space; the Workbench and Shredder stand at z = -0.22 cell, their
-- board behind them, so the piles line the back edge of the core).
local PILE_AT = {
	Plank = Vector3.new(-0.35, 0, -0.42),
	Plastic = Vector3.new(-0.1, 0, -0.42),
	Scrap = Vector3.new(0.13, 0, -0.43),
	Rope = Vector3.new(0.37, 0, -0.42),
}
local S = 1.5 -- pile scale: a 12-stud deck needs chunky piles to read from the play camera
local BOTTLE_COLORS = { Color3.fromRGB(80, 170, 235), Color3.fromRGB(240, 245, 250), Color3.fromRGB(90, 200, 120), Color3.fromRGB(250, 140, 60) }
local SCRAP_COLORS = { Color3.fromRGB(150, 155, 165), Color3.fromRGB(170, 96, 60), Color3.fromRGB(110, 115, 125) }

-- The CFrame (relative to the pile's spot) and size/look of piece i of a pile.
local function pieceLook(item: string, i: number): (CFrame, Vector3, Color3, Enum.Material, Enum.PartType?)
	local r = Random.new(i * 7919 + #item)
	if item == "Plank" then
		local layer, side = (i - 1) // 2, (i - 1) % 2
		local along = layer % 2 == 0
		local off = (side - 0.5) * 0.6
		local cf = CFrame.new(if along then 0 else off, 0.13 + layer * 0.24, if along then off else 0)
			* CFrame.Angles(0, (if along then 0 else math.pi / 2) + r:NextNumber(-0.08, 0.08), 0)
		return cf, Vector3.new(2.2, 0.22, 0.55), Color3.fromRGB(196, 140, 84):Lerp(Color3.fromRGB(150, 100, 58), r:NextNumber()), Enum.Material.Wood, nil
	elseif item == "Plastic" then
		local ring = if i <= 5 then 0 else 1
		local a = i * 2.4
		local rad = if ring == 0 then 0.55 else 0.3
		local cf = CFrame.new(math.cos(a) * rad, 0.24 + ring * 0.4, math.sin(a) * rad) * CFrame.Angles(0, a, math.pi / 2)
		return cf, Vector3.new(0.95, 0.45, 0.45), BOTTLE_COLORS[(i - 1) % #BOTTLE_COLORS + 1], Enum.Material.Glass, Enum.PartType.Cylinder
	elseif item == "Scrap" then
		local a = i * 2.1
		local rad = if i <= 5 then 0.5 else 0.25
		local s = r:NextNumber(0.45, 0.85)
		local cf = CFrame.new(math.cos(a) * rad, s * 0.35 + (if i > 5 then 0.35 else 0), math.sin(a) * rad)
			* CFrame.Angles(r:NextNumber(-0.6, 0.6), r:NextNumber(0, 6.28), r:NextNumber(-0.6, 0.6))
		return cf, Vector3.new(s, s * 0.45, s * 0.8), SCRAP_COLORS[(i - 1) % #SCRAP_COLORS + 1], Enum.Material.CorrodedMetal, nil
	else -- Rope: flat coils stacked, a little off each other
		local cf = CFrame.new(r:NextNumber(-0.08, 0.08), 0.13 + (i - 1) * 0.24, r:NextNumber(-0.08, 0.08)) * CFrame.Angles(0, 0, math.pi / 2)
		return cf, Vector3.new(0.24, 1.3, 1.3), Color3.fromRGB(176, 132, 78), Enum.Material.Fabric, Enum.PartType.Cylinder
	end
end

type Pile = { folder: Folder, shown: { [string]: number } }
local piles: { [Model]: Pile } = {}

local function updatePile(raft: Model, pile: Pile, core: BasePart, animate: boolean)
	local top = core.CFrame * CFrame.new(0, core.Size.Y / 2, 0)
	for item, at in PILE_AT do
		local count = raft:GetAttribute("Store_" .. item)
		local want = 0
		if typeof(count) == "number" and count > 0 then
			want = math.min(L.PileMax, math.ceil(count / ((L.PileStep :: any)[item] or 1)))
		end
		local have = pile.shown[item] or 0
		if want == have then
			continue
		end
		local base = top * CFrame.new(at.X * CELL, 0, at.Z * CELL)
		if want > have then
			for i = have + 1, want do
				local cf, size, color, material, shape = pieceLook(item, i)
				local p = localPart(`{item}Pile{i}`, size, color, material, pile.folder)
				if shape then
					p.Shape = shape
				end
				local final = base * (cf - cf.Position + cf.Position * S)
				p.Size = size * S
				p.CFrame = final -- before the weld below, which keeps today's offset
				if item == "Rope" then
					-- the coil's dark middle, so it reads as rope wound round, not a cheese wheel
					local hole = localPart("RopeHole", Vector3.new(0.26, 0.55, 0.55) * S, Color3.fromRGB(70, 50, 30), Enum.Material.Fabric, p)
					hole.Shape = Enum.PartType.Cylinder
					hole.Anchored = false -- welded: rides along when the coil drops in
					hole.CFrame = final * CFrame.new(0.01, 0, 0)
					local weld = Instance.new("WeldConstraint")
					weld.Part0 = p
					weld.Part1 = hole
					weld.Parent = hole
				end
				if animate then
					p.CFrame = final + Vector3.new(0, 2, 0)
					p.Transparency = 1
					TweenService:Create(p, TweenInfo.new(0.35, Enum.EasingStyle.Bounce, Enum.EasingDirection.Out), { CFrame = final, Transparency = 0 }):Play()
				else
					p.CFrame = final
				end
			end
		else
			for i = have, want + 1, -1 do
				local p = pile.folder:FindFirstChild(`{item}Pile{i}`)
				if p then
					p:Destroy()
				end
			end
		end
		pile.shown[item] = want
	end
end

local function watchPiles(raft: Instance)
	if not raft:IsA("Model") or piles[raft] then
		return
	end
	task.spawn(function()
		local core: BasePart? = nil
		for _ = 1, 60 do
			core = coreOf(raft)
			if core or not raft.Parent then
				break
			end
			task.wait(0.5)
		end
		if not core or not raft.Parent then
			return
		end
		local folder = Instance.new("Folder")
		folder.Name = "SupplyPiles"
		folder.Parent = core
		local pile: Pile = { folder = folder, shown = {} }
		piles[raft] = pile
		updatePile(raft, pile, core, false)
		raft.AttributeChanged:Connect(function(name)
			if name:sub(1, 6) == "Store_" and folder.Parent then
				updatePile(raft, pile, core :: BasePart, true)
			end
		end)
		folder.AncestryChanged:Connect(function()
			if not folder:IsDescendantOf(workspace) then
				piles[raft] = nil
			end
		end)
	end)
end
for _, raft in rafts:GetChildren() do
	watchPiles(raft)
end
rafts.ChildAdded:Connect(watchPiles)

---------------------------------------------------------------------------------------------------------------------
-- 2. "+" spots while holding a floor piece
---------------------------------------------------------------------------------------------------------------------
local NEIGHBOURS = { { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } }
local spotsFolder: Folder? = nil
local spotsRaft: Model? = nil
local spotConns: { RBXScriptConnection } = {}
local holdingFloor = false

local function clearSpots()
	if spotsFolder then
		spotsFolder:Destroy()
		spotsFolder = nil
	end
	for _, c in spotConns do
		c:Disconnect()
	end
	table.clear(spotConns)
	spotsRaft = nil
end

local function drawSpots()
	local raft = myRaft()
	if spotsFolder then
		spotsFolder:Destroy()
		spotsFolder = nil
	end
	if not holdingFloor or not raft or not L.ShowAllBuildSpots then
		return
	end
	local ox, oy, oz = raft:GetAttribute("OriginX"), raft:GetAttribute("OriginY"), raft:GetAttribute("OriginZ")
	if typeof(ox) ~= "number" or typeof(oy) ~= "number" or typeof(oz) ~= "number" then
		return
	end
	local taken: { [string]: boolean } = {}
	for _, child in raft:GetChildren() do
		local gx, gz = child:GetAttribute("GridX"), child:GetAttribute("GridZ")
		if typeof(gx) == "number" and typeof(gz) == "number" then
			taken[`{gx},{gz}`] = true
		end
	end
	local folder = Instance.new("Folder")
	folder.Name = "BuildSpots"
	folder.Parent = workspace
	spotsFolder = folder
	local R = Config.RAFT_MAX_RADIUS
	local seen: { [string]: boolean } = {}
	for key in taken do
		local gx, gz = string.match(key, "^(-?%d+),(-?%d+)$")
		local x0, z0 = tonumber(gx), tonumber(gz)
		if not x0 or not z0 then
			continue
		end
		for _, d in NEIGHBOURS do
			local x, z = x0 + d[1], z0 + d[2]
			local k = `{x},{z}`
			if taken[k] or seen[k] or math.abs(x) > R or math.abs(z) > R then
				continue
			end
			seen[k] = true
			local at = Vector3.new(ox + x * CELL, oy, oz + z * CELL)
			local pad = localPart("Spot", Vector3.new(CELL - 1.2, 0.2, CELL - 1.2), Color3.fromRGB(110, 255, 140), Enum.Material.Neon, folder)
			pad.CFrame = CFrame.new(at + Vector3.new(0, Config.RAFT_PIECE_THICKNESS / 2 - 0.3, 0))
			pad.Transparency = 0.65
			local tag = Instance.new("BillboardGui")
			tag.Size = UDim2.fromOffset(54, 54)
			tag.StudsOffsetWorldSpace = Vector3.new(0, 2.2, 0)
			tag.MaxDistance = 140
			tag.LightInfluence = 0
			tag.Parent = pad
			local plus = Instance.new("TextLabel")
			plus.Size = UDim2.fromScale(1, 1)
			plus.BackgroundTransparency = 1
			plus.Text = "+"
			plus.Font = Enum.Font.FredokaOne
			plus.TextScaled = true
			plus.TextColor3 = Color3.new(1, 1, 1)
			plus.TextStrokeColor3 = Color3.fromRGB(30, 140, 60)
			plus.TextStrokeTransparency = 0
			plus.Parent = tag
		end
	end
	if spotsRaft ~= raft then
		for _, c in spotConns do
			c:Disconnect()
		end
		table.clear(spotConns)
		spotsRaft = raft
		local function again()
			task.defer(drawSpots)
		end
		table.insert(spotConns, raft.ChildAdded:Connect(again))
		table.insert(spotConns, raft.ChildRemoved:Connect(again))
	end
end

local function isFloorTool(tool: any): boolean
	if typeof(tool) ~= "string" or tool:sub(1, 6) ~= "Piece:" then
		return false
	end
	local kind = tool:sub(7)
	return (Config.RAFT_PIECES :: any)[kind] ~= nil
end

HudBus.StateChanged:Connect(function(key: string, value: any)
	if key == "Tool" then
		local now = isFloorTool(value)
		if now ~= holdingFloor then
			holdingFloor = now
			if now then
				drawSpots()
			else
				clearSpots()
			end
		end
	end
end)
holdingFloor = isFloorTool(HudBus.GetState("Tool"))
if holdingFloor then
	drawSpots()
end

-- The pads breathe a little so they read as "tap me".
RunService.RenderStepped:Connect(function()
	local folder = spotsFolder
	if not folder then
		return
	end
	local t = 0.55 + math.sin(os.clock() * 4) * 0.12
	for _, pad in folder:GetChildren() do
		if pad:IsA("BasePart") then
			pad.Transparency = t
		end
	end
end)

---------------------------------------------------------------------------------------------------------------------
-- 3. Shiny loot
---------------------------------------------------------------------------------------------------------------------
local GOLD = Color3.fromRGB(255, 214, 90)

local function dressShiny(part: Instance)
	if not part:IsA("BasePart") or part:GetAttribute("Shiny") ~= true or part:FindFirstChild("ShinyBeamTop") then
		return
	end
	local bottom = Instance.new("Attachment")
	bottom.Name = "ShinyBeamBottom"
	bottom.Position = Vector3.new(0, 0, 0)
	bottom.Parent = part
	local top = Instance.new("Attachment")
	top.Name = "ShinyBeamTop"
	-- the part spins: keep the top straight above it in world space each frame (below)
	top.Parent = part
	local beam = Instance.new("Beam")
	beam.Attachment0 = bottom
	beam.Attachment1 = top
	beam.Width0 = 4
	beam.Width1 = 1.5
	beam.FaceCamera = true
	beam.LightEmission = 0.4 -- full emission washes gold out to white at night
	beam.LightInfluence = 0
	beam.Color = ColorSequence.new(Color3.fromRGB(255, 190, 40), Color3.fromRGB(255, 236, 130))
	beam.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.6, 0.35), NumberSequenceKeypoint.new(1, 1) })
	beam.Segments = 1
	beam.Parent = part
	local sparkle = Instance.new("ParticleEmitter")
	sparkle.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	sparkle.Color = ColorSequence.new(GOLD)
	sparkle.LightEmission = 1
	sparkle.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.9), NumberSequenceKeypoint.new(1, 0) })
	sparkle.Lifetime = NumberRange.new(0.8, 1.4)
	sparkle.Rate = 14
	sparkle.Speed = NumberRange.new(1.5, 4)
	sparkle.SpreadAngle = Vector2.new(180, 180)
	sparkle.Parent = bottom
	local light = Instance.new("PointLight")
	light.Color = GOLD
	light.Range = 14
	light.Brightness = 2
	light.Parent = bottom
	local tag = Instance.new("BillboardGui")
	tag.Name = "ShinyTag"
	tag.Size = UDim2.fromOffset(46, 46)
	tag.StudsOffsetWorldSpace = Vector3.new(0, 5, 0)
	tag.AlwaysOnTop = true
	tag.MaxDistance = 260
	tag.LightInfluence = 0
	tag.Parent = part
	local icon = Instance.new("TextLabel")
	icon.Size = UDim2.fromScale(1, 1)
	icon.BackgroundTransparency = 1
	icon.Text = "✨"
	icon.TextScaled = true
	icon.Parent = tag
	-- a chime if it is near my raft (it showed up for us)
	local raft = myRaft()
	local core = raft and coreOf(raft)
	if core and (core.Position - part.Position).Magnitude < 160 then
		Audio.Play("Coin", part.Position, 1.4)
	end
end

local shinyFolder = workspace:WaitForChild("FloatingDebris", 30)
local shinies: { [BasePart]: boolean } = {}
local function watchDebris(part: Instance)
	if not part:IsA("BasePart") then
		return
	end
	local function check()
		if part:GetAttribute("Shiny") == true then
			dressShiny(part)
			shinies[part] = true
		end
	end
	check()
	part:GetAttributeChangedSignal("Shiny"):Connect(check)
end
if shinyFolder then
	for _, d in shinyFolder:GetChildren() do
		watchDebris(d)
	end
	shinyFolder.ChildAdded:Connect(watchDebris)
	shinyFolder.ChildRemoved:Connect(function(d)
		if d:IsA("BasePart") then
			shinies[d] = nil
		end
	end)
end

-- Keep each beam pointing straight up (the bundle turns slowly) and bob the ✨.
RunService.RenderStepped:Connect(function()
	local t = os.clock()
	for part in shinies do
		local top = part:FindFirstChild("ShinyBeamTop") :: Attachment?
		if top then
			top.WorldPosition = part.Position + Vector3.new(0, 34, 0)
		end
		local tag = part:FindFirstChild("ShinyTag") :: BillboardGui?
		if tag then
			tag.StudsOffsetWorldSpace = Vector3.new(0, 5 + math.sin(t * 3) * 0.6, 0)
		end
	end
end)
