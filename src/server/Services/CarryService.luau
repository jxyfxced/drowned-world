--!strict
-- Carrying things through the air (brother A 2026-12-09: "pick up / drag items in the air to drop in the fire,
-- shredder, food in the pot", like 99 Nights). Some things don't go in your bag when you catch them
-- (Config.CARRY_ITEMS, and fish when CARRY_FISH): they float in front of you. Aim to move them; let go:
--   over the Fire / Shredder / Pot  -> a drop handler uses it (SupplyBenchService registers it),
--   anywhere else                  -> it lies loose on the deck (or floats on the water). Loose things can be picked
--                                      up again, opened (a Supply crate) - and stolen by raiders (MimicService).
-- "Bag" puts the thing you carry in your bag (if it fits). Catching something new while carrying: the old one goes
-- to your bag (or drops at your feet if it can't).
-- Loose things: workspace.Loose, Parts named "Loose", attributes Item, Amount, RaftName, CarriedBy (UserId),
-- StolenBy (true while a raider has it). Player attribute "Carrying" = item name while you hold one.
--
-- Remotes.Carry  client -> server: ("Grab", part) | ("Aim", Vector3) | ("Drop") | ("Bag") | ("Sack", part) | ("Unsack")
--                client -> server also: ("AirDrop") throw an Air Drop from the bag (Config.AIR_DROP)
--                server -> client: ("Hold", part) | ("Let", item, where) where = "Fire" | "Shredder" | "Pot" | "Deck" | "Bag" | "Sea"
-- Server API:
--   CarryService.Give(player, item, amount, from?)     -- the thing appears (at from) in the player's hands
--   CarryService.Spawn(raft, item, amount, at): BasePart -- a loose thing lying at `at`
--   CarryService.LooseFor(raft): { BasePart }           -- loose things of that raft nobody holds
--   CarryService.Steal(part, model) / CarryService.Release(part, at)
--   CarryService.SetDropHandler(fn(player, raft, part, item, amount) -> string?)  -- returns where it went, or nil
--   CarryService.SetStoreAdder(fn(raft, item, n))      -- where a Supply crate's materials go (the crew store)
--   CarryService.SupplyDrop(raft)                       -- a helicopter drops a Supply crate on the raft
--   CarryService.GetSack(player): { {item, amount} }    -- a copy of the sack (ResumeService snapshot)
--   CarryService.SetSack(player, list)                  -- replace the sack; checks names/amounts, max SackMax
--   CarryService.Stash(player, item, amount) -> "Sack"|"Hands"|"Ground"  -- a found thing: sack, else hands, else feet
--   Also InventoryService's "Grab" router: InventoryService.Add of a Grab item (Config.ITEM_SECTIONS) lands here (Stash).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local CanAct = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("CanAct"))
local InventoryService = require(script.Parent:WaitForChild("InventoryService"))
local RaftService = require(script.Parent:WaitForChild("RaftService"))
local DebrisService = require(script.Parent:WaitForChild("DebrisService"))
local SurvivalService = require(script.Parent:WaitForChild("SurvivalService"))

local CarryService = {}

local folder: Folder
local carryEvent: RemoteEvent
local carrying: { [Player]: BasePart } = {}
local aims: { [Player]: Vector3 } = {}
local stolen: { [BasePart]: Model } = {}
local lastRequest: { [Player]: number } = {}
local lastAirDrop: { [Player]: number } = {}
local dropHandler: ((Player, Model, BasePart, string, number) -> string?)? = nil
local storeAdder: ((Model, string, number) -> ())? = nil
-- The sack (99 Nights' sack, brother A 2026-12-09: "you can't pick up items, do it like the popular games"): tap a thing
-- with the Sack out and it flies in; Unsack takes the last one out into your hands. Player attributes "SackCount" and
-- "Sack" (item names, comma list, for the HUD). Lost when you leave, unless ResumeService keeps it in a run snapshot.
local sacks: { [Player]: { { item: string, amount: number, eat: number? } } } = {} -- eat: a food's hunger (Eat)

-- How many things your sack holds: 5, or BIG_SACK_SIZE once you crafted a Big Sack (99 Nights: Old Sack 5 -> bigger).
local function sackMax(player: Player): number
	return if InventoryService.Get(player, "BigSack") > 0 then Config.BIG_SACK_SIZE else Config.SACK_SIZE
end

local function showSack(player: Player)
	local list = sacks[player] or {}
	player:SetAttribute("SackMax", sackMax(player))
	local names = {}
	for _, e in list do
		table.insert(names, e.item)
	end
	player:SetAttribute("SackCount", #list)
	player:SetAttribute("Sack", table.concat(names, ","))
end

local LOOK: { [string]: { Size: Vector3, Color: Color3, Material: Enum.Material, Shape: Enum.PartType? } } = {
	Junk = { Size = Vector3.new(2.6, 2, 2), Color = Color3.fromRGB(214, 84, 54), Material = Enum.Material.Metal, Shape = Enum.PartType.Cylinder },
	GasSmall = { Size = Vector3.new(1.2, 1.5, 0.7), Color = Color3.fromRGB(230, 50, 40), Material = Enum.Material.SmoothPlastic },
	GasMedium = { Size = Vector3.new(1.7, 2.1, 0.9), Color = Color3.fromRGB(230, 50, 40), Material = Enum.Material.SmoothPlastic },
	GasBig = { Size = Vector3.new(2.3, 2.8, 1.2), Color = Color3.fromRGB(240, 190, 30), Material = Enum.Material.SmoothPlastic },
	SupplyCrate = { Size = Vector3.new(3.4, 2.6, 3.4), Color = Color3.fromRGB(196, 140, 80), Material = Enum.Material.WoodPlanks },
	Drumstick = { Size = Vector3.new(1.6, 1.6, 1.6), Color = Color3.fromRGB(200, 120, 60), Material = Enum.Material.SmoothPlastic, Shape = Enum.PartType.Ball },
	Stew = { Size = Vector3.new(0.7, 1.7, 1.7), Color = Color3.fromRGB(236, 226, 205), Material = Enum.Material.SmoothPlastic, Shape = Enum.PartType.Cylinder },
	Cup = { Size = Vector3.new(0.9, 1.4, 0.9), Color = Color3.fromRGB(120, 200, 255), Material = Enum.Material.Glass },
	MegaCup = { Size = Vector3.new(1.3, 2, 1.3), Color = Color3.fromRGB(255, 140, 190), Material = Enum.Material.SmoothPlastic },
	Tomato = { Size = Vector3.new(1.1, 1.1, 1.1), Color = Color3.fromRGB(220, 40, 35), Material = Enum.Material.SmoothPlastic, Shape = Enum.PartType.Ball }, -- B-AI: raft garden fruit
	GrilledFish = { Size = Vector3.new(2, 0.9, 0.7), Color = Color3.fromRGB(196, 120, 60), Material = Enum.Material.SmoothPlastic, Shape = Enum.PartType.Ball },
	-- Net catches (Config.HAND_CATCH), the same looks as the floating debris.
	Plank = { Size = Vector3.new(3.4, 0.7, 2.5), Color = Color3.fromRGB(160, 110, 60), Material = Enum.Material.WoodPlanks }, -- + PlankLook mesh
	Plastic = { Size = Vector3.new(1.6, 1.6, 1.6), Color = Color3.fromRGB(80, 170, 230), Material = Enum.Material.Plastic },
	Scrap = { Size = Vector3.new(1.8, 0.8, 1.4), Color = Color3.fromRGB(150, 155, 165), Material = Enum.Material.Metal },
	Rope = { Size = Vector3.new(1.6, 1.6, 1.6), Color = Color3.fromRGB(200, 170, 110), Material = Enum.Material.Fabric, Shape = Enum.PartType.Ball },
}
local BUNDLE_LOOK = { Size = Vector3.new(1.4, 1.1, 1.4), Color = Color3.fromRGB(196, 160, 110), Material = Enum.Material.Fabric }
local FISH_LOOK = { Size = Vector3.new(2, 0.9, 0.7), Color = Color3.fromRGB(110, 170, 220), Material = Enum.Material.SmoothPlastic, Shape = Enum.PartType.Ball }

local function surfaceY(): number
	return Config.RAFT_DECK_Y + Config.WATER_SURFACE_OFFSET
end

local function rootOf(player: Player): BasePart?
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if root and root:IsA("BasePart") and hum and hum.Health > 0 then
		return root
	end
	return nil
end

local function decorate(part: BasePart, item: string)
	if item == "GasSmall" or item == "GasMedium" or item == "GasBig" then
		local cap = Instance.new("Part")
		cap.Name = "Cap"
		cap.Anchored = false
		cap.CanCollide = false
		cap.Massless = true
		cap.Size = Vector3.new(part.Size.X * 0.3, part.Size.Y * 0.18, part.Size.X * 0.3)
		cap.Color = Color3.fromRGB(40, 40, 45)
		cap.CFrame = part.CFrame * CFrame.new(part.Size.X * 0.25, part.Size.Y * 0.55, 0)
		local weld = Instance.new("WeldConstraint")
		weld.Part0 = part
		weld.Part1 = cap
		weld.Parent = cap
		cap.Parent = part
	elseif item == "Drumstick" then
		local bone = Instance.new("Part")
		bone.Name = "Bone"
		bone.Anchored = false
		bone.CanCollide = false
		bone.Massless = true
		bone.Size = Vector3.new(0.4, 1.4, 0.4)
		bone.Color = Color3.fromRGB(250, 245, 230)
		bone.CFrame = part.CFrame * CFrame.new(0, 1, 0) * CFrame.Angles(0, 0, math.rad(30))
		local weld = Instance.new("WeldConstraint")
		weld.Part0 = part
		weld.Part1 = bone
		weld.Parent = bone
		bone.Parent = part
	elseif item == "Stew" then
		-- A bowl: the cylinder lies on its side as the bowl's body; a brown stew top and a spoon (code-built).
		part.CFrame = part.CFrame * CFrame.Angles(0, 0, math.rad(90))
		local top = Instance.new("Part")
		top.Name = "StewTop"
		top.Shape = Enum.PartType.Cylinder
		top.Anchored = false
		top.CanCollide = false
		top.CanQuery = false
		top.Massless = true
		top.Size = Vector3.new(0.12, 1.45, 1.45)
		top.Color = Color3.fromRGB(170, 96, 40)
		top.Material = Enum.Material.SmoothPlastic
		top.CFrame = part.CFrame * CFrame.new(0.32, 0, 0)
		local w = Instance.new("WeldConstraint")
		w.Part0 = part
		w.Part1 = top
		w.Parent = top
		top.Parent = part
		local spoon = Instance.new("Part")
		spoon.Name = "Spoon"
		spoon.Anchored = false
		spoon.CanCollide = false
		spoon.CanQuery = false
		spoon.Massless = true
		spoon.Size = Vector3.new(0.12, 0.18, 1.5)
		spoon.Color = Color3.fromRGB(200, 205, 215)
		spoon.Material = Enum.Material.Metal
		spoon.CFrame = part.CFrame * CFrame.new(0.55, 0.2, 0.2) * CFrame.Angles(math.rad(0), 0, math.rad(0)) * CFrame.Angles(0.5, 0, 0)
		local w2 = Instance.new("WeldConstraint")
		w2.Part0 = part
		w2.Part1 = spoon
		w2.Parent = spoon
		spoon.Parent = part
		local steam = Instance.new("ParticleEmitter")
		steam.Texture = "rbxasset://textures/particles/smoke_main.dds"
		steam.Color = ColorSequence.new(Color3.fromRGB(255, 255, 255))
		steam.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.7), NumberSequenceKeypoint.new(1, 1) })
		steam.Size = NumberSequence.new(0.4, 1.2)
		steam.Lifetime = NumberRange.new(1, 1.6)
		steam.Rate = 4
		steam.Speed = NumberRange.new(1, 2)
		steam.EmissionDirection = Enum.NormalId.Right
		steam.Parent = top
	end -- SupplyCrate: plain wood planks, no 📦 sticker (2026-12-11 "there shouldn't be any writing on the crates")
end

-- Makes a thing and its little extra parts (a cap, a bone, a spoon) `scale` times bigger, keeping them in place
-- (brother A 2026-12-10: "make all items slightly bigger").
local function grow(part: BasePart, scale: number)
	if scale == 1 then
		return
	end
	local welds = {}
	for _, d in part:GetDescendants() do
		if d:IsA("WeldConstraint") and d.Enabled then
			d.Enabled = false
			table.insert(welds, d)
		end
	end
	for _, d in part:GetDescendants() do
		if d:IsA("BasePart") then
			local rel = part.CFrame:ToObjectSpace(d.CFrame)
			d.Size *= scale
			d.CFrame = part.CFrame * (rel - rel.Position + rel.Position * scale)
		end
	end
	part.Size *= scale
	for _, w in welds do
		w.Enabled = true
	end
end

-- A loose thing (not yet anywhere special).
local function make(raft: Model?, item: string, amount: number, at: Vector3): BasePart
	-- Anything dropped from the bag that has no look of its own and is not a fish: a small canvas bundle.
	local look = LOOK[item] or (if (Config.FISH_TYPES :: any)[item] then FISH_LOOK else BUNDLE_LOOK)
	-- The same Studio AI look it had floating in the sea (Scrap, Plastic, Rope, drinks...): a net catch or a bag drop
	-- used to become a plain grey block here (scrap "turned into a stud"). Planks keep PlankLook below.
	local mesh = if item ~= "Plank" then DebrisService.MeshFor(item) else nil
	local part: BasePart = mesh or Instance.new("Part")
	part.Name = "Loose"
	part.Anchored = true
	part.CanCollide = false
	part.CanTouch = false
	part.CanQuery = true -- clients click it to pick it up
	if mesh then
		local meshLook = (Config.DEBRIS_MESHES :: any)[item]
		part.Size = (meshLook and meshLook.Size) or look.Size
		part.Material = Enum.Material.Plastic -- the texture is the look
	else
		part.Size = look.Size
		part.Color = look.Color
		part.Material = look.Material
		if look.Shape and part:IsA("Part") then
			part.Shape = look.Shape
		end
	end
	part.CFrame = CFrame.new(at)
	part:SetAttribute("Item", item)
	part:SetAttribute("Amount", amount)
	part:SetAttribute("RaftName", if raft then raft.Name else "")
	decorate(part, item)
	grow(part, Config.ITEM_SCALE)
	if item == "Plank" then
		require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("PlankLook")).Apply(part)
	end
	if item == "SupplyCrate" then
		local prompt = Instance.new("ProximityPrompt")
		prompt.ActionText = "Open"
		prompt.ObjectText = "Supplies"
		prompt.KeyboardKeyCode = Enum.KeyCode.R -- not E: it lands by the Workbench, whose E prompt would hide it
		prompt.HoldDuration = 0.6
		prompt.MaxActivationDistance = 10
		prompt.RequiresLineOfSight = false
		prompt.Parent = part
		prompt.Triggered:Connect(function(player)
			if part.Parent ~= folder or stolen[part] or part:GetAttribute("CarriedBy") ~= nil then
				return
			end
			local mine = RaftService.GetPlayRaft(player)
			if not mine or mine.Name ~= part:GetAttribute("RaftName") then
				return
			end
			for mat, n in (Config :: any).SUPPLY_CRATE do
				if storeAdder then
					storeAdder(mine, mat, n)
				else
					InventoryService.Add(player, mat, n)
				end
			end
			carryEvent:FireClient(player, "Let", item, "Opened")
			part:Destroy()
		end)
	end
	-- Cap the loose things per raft: the oldest goes (it washed away).
	if raft then
		local list = CarryService.LooseFor(raft)
		if #list >= 24 then
			list[1]:Destroy()
		end
	end
	part.Parent = folder
	return part
end

local function raftOf(part: BasePart): Model?
	local rafts = workspace:FindFirstChild("Rafts")
	local name = part:GetAttribute("RaftName")
	local raft = rafts and typeof(name) == "string" and rafts:FindFirstChild(name)
	return if raft and raft:IsA("Model") then raft else nil
end

-- Lay a thing down where it was let go: on a floor of the raft if there is one under it, else on the water.
local function layDown(part: BasePart, at: Vector3)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	local rafts = workspace:FindFirstChild("Rafts")
	params.FilterDescendantsInstances = if rafts then { rafts } else {}
	local hit = workspace:Raycast(at + Vector3.new(0, 6, 0), Vector3.new(0, -20, 0), params)
	local upright = part:GetAttribute("Item") == "Stew" -- a bowl: its cylinder axis (X) points up
	local half = if upright then part.Size.X / 2 else part.Size.Y / 2
	local y = if hit then hit.Position.Y + half else surfaceY() + half * 0.4
	part.CFrame = CFrame.new(at.X, y, at.Z) * CFrame.Angles(0, math.random() * math.pi * 2, 0)
		* (if upright then CFrame.Angles(0, 0, math.rad(90)) else CFrame.identity)
	part:SetAttribute("CarriedBy", nil)
end

local function stopCarry(player: Player)
	carrying[player] = nil
	aims[player] = nil
	player:SetAttribute("Carrying", nil)
end

-- The carried thing into the bag; false if it doesn't fit.
local function toBag(player: Player, part: BasePart): boolean
	local item = part:GetAttribute("Item") :: string
	local amount = (part:GetAttribute("Amount") :: number?) or 1
	local list = sacks[player] or {}
	if #list >= sackMax(player) then
		return false
	end
	local eat = part:GetAttribute("Eat")
	table.insert(list, { item = item, amount = amount, eat = if typeof(eat) == "number" then eat else nil })
	sacks[player] = list
	showSack(player)
	part:Destroy()
	return true
end

local function letGo(player: Player, toBagFirst: boolean)
	local part = carrying[player]
	if not part then
		return
	end
	stopCarry(player)
	if not part.Parent then
		return
	end
	local item = part:GetAttribute("Item") :: string
	if toBagFirst and toBag(player, part) then
		carryEvent:FireClient(player, "Let", item, "Bag")
		return
	end
	local raft = raftOf(part) or RaftService.GetPlayRaft(player)
	if dropHandler and raft and not toBagFirst then
		local where = dropHandler(player, raft, part, item, (part:GetAttribute("Amount") :: number?) or 1)
		if where then
			carryEvent:FireClient(player, "Let", item, where)
			if part.Parent then
				part:Destroy()
			end
			return
		end
	end
	layDown(part, part.Position)
	carryEvent:FireClient(player, "Let", item, "Deck")
end

local function startCarry(player: Player, part: BasePart)
	if carrying[player] then
		letGo(player, true) -- the old one to the bag (or at your feet)
	end
	carrying[player] = part
	part:SetAttribute("CarriedBy", player.UserId)
	player:SetAttribute("Carrying", part:GetAttribute("Item"))
	carryEvent:FireClient(player, "Hold", part)
end

function CarryService.Give(player: Player, item: string, amount: number, from: Vector3?)
	local root = rootOf(player)
	if not root then
		InventoryService.Add(player, item, amount)
		return
	end
	local raft = RaftService.GetPlayRaft(player)
	local at = from or (root.Position + root.CFrame.LookVector * Config.CARRY_HOLD_DISTANCE)
	local part = make(raft, item, amount, at)
	startCarry(player, part)
end

-- A thing found by the player (break-in loot, a chopped tree, a lost sack): into the sack if there is room, else into
-- empty hands, else it lands at their feet. Returns where it went: "Sack" | "Hands" | "Ground".
function CarryService.Stash(player: Player, item: string, amount: number): string
	local list = sacks[player] or {}
	if #list < sackMax(player) then
		table.insert(list, { item = item, amount = amount })
		sacks[player] = list
		showSack(player)
		return "Sack"
	end
	local root = rootOf(player)
	local raft = RaftService.GetPlayRaft(player)
	if not root then
		return "Ground"
	end
	local at = root.Position + root.CFrame.LookVector * Config.CARRY_HOLD_DISTANCE
	local part = make(raft, item, amount, at)
	if not carrying[player] then
		startCarry(player, part)
		return "Hands"
	end
	layDown(part, at + Vector3.new(math.random() * 2 - 1, 0, math.random() * 2 - 1))
	return "Ground"
end

function CarryService.Spawn(raft: Model, item: string, amount: number, at: Vector3): BasePart
	local part = make(raft, item, amount, at)
	layDown(part, at)
	return part
end

function CarryService.LooseFor(raft: Model): { BasePart }
	local list = {}
	for _, p in folder:GetChildren() do
		if p:IsA("BasePart") and p:GetAttribute("RaftName") == raft.Name and p:GetAttribute("CarriedBy") == nil and not stolen[p] then
			table.insert(list, p)
		end
	end
	return list
end

function CarryService.Steal(part: BasePart, model: Model)
	stolen[part] = model
	part:SetAttribute("StolenBy", true)
end

function CarryService.Release(part: BasePart, at: Vector3)
	stolen[part] = nil
	part:SetAttribute("StolenBy", nil)
	if part.Parent then
		layDown(part, at)
	end
end

function CarryService.SetDropHandler(fn: (Player, Model, BasePart, string, number) -> string?)
	dropHandler = fn
end

function CarryService.SetStoreAdder(fn: (Model, string, number) -> ())
	storeAdder = fn
end

-- A copy of the player's sack (ResumeService takes it while the player leaves).
function CarryService.GetSack(player: Player): { { item: string, amount: number } }
	local out = {}
	for _, e in sacks[player] or {} do
		table.insert(out, { item = e.item, amount = e.amount, eat = e.eat })
	end
	return out
end

-- Replace the sack (ResumeService restore; the list comes from a save, so every entry is checked).
function CarryService.SetSack(player: Player, list: any)
	local clean = {}
	if typeof(list) == "table" then
		for _, e in list do
			if #clean >= sackMax(player) then
				break
			end
			if typeof(e) == "table" and typeof(e.item) == "string" and #e.item > 0 and #e.item <= 32
				and string.match(e.item, "^%a+$") ~= nil and typeof(e.amount) == "number" and e.amount == e.amount
				and e.amount >= 1 and e.amount % 1 == 0 then
				local eat = if typeof(e.eat) == "number" and e.eat == e.eat and e.eat > 0 then math.min(e.eat, Config.MAX_HUNGER) else nil
				table.insert(clean, { item = e.item, amount = math.min(e.amount, Config.INVENTORY_MAX_PER_ITEM), eat = eat })
			end
		end
	end
	sacks[player] = clean
	showSack(player)
end

-- Helicopter drop: a little chopper crosses over the raft and drops a Supply crate on a parachute.
-- `at` (optional): where the crate comes down (a thrown Air Drop); default = by the raft's core.
function CarryService.SupplyDrop(raft: Model, at: Vector3?)
	local ox, oz = raft:GetAttribute("OriginX"), raft:GetAttribute("OriginZ")
	if not at and (typeof(ox) ~= "number" or typeof(oz) ~= "number") then
		return
	end
	local core = if at then Vector3.new(at.X, Config.RAFT_DECK_Y, at.Z) else Vector3.new(ox :: number, Config.RAFT_DECK_Y, oz :: number)
	local heli = Instance.new("Model")
	heli.Name = "SupplyHelicopter"
	local function p(name: string, size: Vector3, offset: CFrame, color: Color3, mat: Enum.Material?): Part
		local x = Instance.new("Part")
		x.Name = name
		x.Anchored = true
		x.CanCollide = false
		x.CanQuery = false
		x.Size = size
		x.Color = color
		x.Material = mat or Enum.Material.SmoothPlastic
		x:SetAttribute("Offset", offset)
		x.Parent = heli
		return x
	end
	local body = p("Body", Vector3.new(5, 4, 9), CFrame.new(), Color3.fromRGB(240, 200, 40))
	p("Window", Vector3.new(4.6, 2, 0.4), CFrame.new(0, 0.6, -4.5), Color3.fromRGB(120, 200, 240), Enum.Material.Glass)
	p("Tail", Vector3.new(1.2, 1.2, 8), CFrame.new(0, 0.8, 8), Color3.fromRGB(240, 200, 40))
	p("TailFin", Vector3.new(0.4, 3, 2), CFrame.new(0, 2, 11.5), Color3.fromRGB(220, 60, 50))
	p("Mast", Vector3.new(0.6, 1.4, 0.6), CFrame.new(0, 2.7, 0), Color3.fromRGB(60, 60, 65))
	local rotor = p("Rotor", Vector3.new(18, 0.3, 1.1), CFrame.new(0, 3.5, 0), Color3.fromRGB(50, 50, 55))
	heli.PrimaryPart = body
	local dir = Vector3.new(1, 0, 0.3).Unit
	local start = core - dir * 160 + Vector3.new(0, 45, 0)
	local finish = core + dir * 160 + Vector3.new(0, 45, 0)
	heli.Parent = workspace
	local t0 = os.clock()
	local dropped = false
	local conn: RBXScriptConnection
	conn = RunService.Heartbeat:Connect(function()
		local a = (os.clock() - t0) / Config.SUPPLY_DROP_FLY_SECONDS
		if a >= 1 or not raft.Parent then
			conn:Disconnect()
			heli:Destroy()
			return
		end
		local pos = start:Lerp(finish, a)
		local base = CFrame.lookAt(pos, pos + dir) * CFrame.Angles(0, math.pi, 0)
		for _, x in heli:GetChildren() do
			if x:IsA("BasePart") then
				local off = x:GetAttribute("Offset") :: CFrame
				x.CFrame = base * off * (if x == rotor then CFrame.Angles(0, os.clock() * 25, 0) else CFrame.new())
			end
		end
		if not dropped and a >= 0.5 then
			dropped = true
			-- The crate falls under a parachute and lands by the core.
			local land = if at then core else core + Vector3.new(math.random(-4, 4), 0, math.random(-4, 4))
			local crate = make(raft, "SupplyCrate", 1, pos - Vector3.new(0, 3, 0))
			crate:SetAttribute("CarriedBy", -1) -- nobody can grab it mid-air
			local chute = Instance.new("Part")
			chute.Name = "Parachute"
			chute.Anchored = true
			chute.CanCollide = false
			chute.CanQuery = false
			chute.Shape = Enum.PartType.Ball
			chute.Size = Vector3.new(8, 3, 8)
			chute.Color = Color3.fromRGB(255, 255, 255)
			chute.Parent = crate
			local fall = TweenService:Create(crate, TweenInfo.new(4, Enum.EasingStyle.Sine, Enum.EasingDirection.Out), { CFrame = CFrame.new(land + Vector3.new(0, 1.3, 0)) })
			local follow = RunService.Heartbeat:Connect(function()
				chute.CFrame = crate.CFrame * CFrame.new(0, 6, 0)
			end)
			fall:Play()
			fall.Completed:Once(function()
				follow:Disconnect()
				chute:Destroy()
				if crate.Parent then
					layDown(crate, land)
				end
			end)
		end
	end)
end

local function onRequest(player: Player, action: any, arg: any)
	if action == "Aim" then
		if typeof(arg) == "Vector3" and arg == arg then
			aims[player] = arg
		end
		return
	end
	if action ~= "Drop" and not CanAct.Check(player) then
		return -- down or dead: hands off (CanAct); letting go still works
	end
	local now = os.clock()
	if now - (lastRequest[player] or 0) < 0.15 then
		return
	end
	lastRequest[player] = now
	if action == "Grab" then
		local root = rootOf(player)
		if typeof(arg) ~= "Instance" or not arg:IsA("BasePart") or arg.Parent ~= folder or not root then
			return
		end
		local part = arg :: BasePart
		if part:GetAttribute("CarriedBy") ~= nil or stolen[part] then
			return
		end
		local mine = RaftService.GetPlayRaft(player)
		local name = part:GetAttribute("RaftName")
		if name ~= "" and (not mine or mine.Name ~= name) then
			return -- another crew's things
		end
		if (part.Position - root.Position).Magnitude > Config.CARRY_REACH + 4 then
			return
		end
		local eat = part:GetAttribute("Eat")
		if typeof(eat) == "number" then
			-- Food (brother A 2026-12-11): food that needs no cooking is eaten right off the ground; cooked food (a
			-- bowl of stew, a grilled fish) goes into your hand (FoodService: the Food slot), to eat when you pick it.
			local FoodService = require(script.Parent:WaitForChild("FoodService")) :: any
			local item = part:GetAttribute("Item") :: string
			local food = Config.FOODS[item]
			if food and food.Cooked then
				if FoodService.ToHand(player, item, eat) then
					carryEvent:FireClient(player, "Let", item, "Hand")
					part:Destroy()
				end
				return
			end
			FoodService.Eat(player, item, eat)
			carryEvent:FireClient(player, "Let", item, "Ate")
			part:Destroy()
			return
		end
		local drink = part:GetAttribute("Drink")
		if typeof(drink) == "number" then
			-- A drink a helper made (Mo's cups): picking it up drinks it.
			SurvivalService.Drink(player, drink)
			carryEvent:FireClient(player, "Let", part:GetAttribute("Item"), "Drank")
			part:Destroy()
			return
		end
		startCarry(player, part)
	elseif action == "Sack" then
		-- Tap a loose thing with the Sack out: it flies into the sack (reach a bit longer than grabbing).
		local root = rootOf(player)
		if typeof(arg) ~= "Instance" or not arg:IsA("BasePart") or arg.Parent ~= folder or not root then
			return
		end
		local part = arg :: BasePart
		local cooked = Config.FOODS[part:GetAttribute("Item") :: string]
		if part:GetAttribute("CarriedBy") ~= nil or stolen[part] or part:GetAttribute("Drink") ~= nil
			or (cooked and cooked.Cooked) then
			return -- raw food goes in the sack (brother A 2026-12-11); cooked food goes in your hand, drinks are drunk
		end
		local mine = RaftService.GetPlayRaft(player)
		local name = part:GetAttribute("RaftName")
		if name ~= "" and (not mine or mine.Name ~= name) then
			return
		end
		if (part.Position - root.Position).Magnitude > Config.SACK_REACH then
			return
		end
		local item = part:GetAttribute("Item")
		if toBag(player, part) then
			carryEvent:FireClient(player, "Let", item, "Bag")
		else
			carryEvent:FireClient(player, "Let", item, "Full")
		end
	elseif action == "Unsack" then
		-- The last thing out of the sack, into your hands (aim it at the fire / shredder, or let go anywhere).
		local list = sacks[player]
		local root = rootOf(player)
		if not list or #list == 0 or not root then
			return
		end
		if carrying[player] then
			letGo(player, false)
		end
		local e = table.remove(list)
		showSack(player)
		local raft = RaftService.GetPlayRaft(player)
		local part = make(raft, e.item, e.amount, root.Position + root.CFrame.LookVector * Config.CARRY_HOLD_DISTANCE)
		if e.eat then
			part:SetAttribute("Eat", e.eat) -- food out of the sack: drop it, then tap it to eat
		end
		startCarry(player, part)
	elseif action == "AirDrop" then
		-- Throw an Air Drop from the bag (boss 2026-12-11): a red flare lands in front of you, the helicopter drops the
		-- crate there, and the thrower sees a short scene. The server picks the spot from where the character faces.
		local A = (Config :: any).AIR_DROP
		local root = rootOf(player)
		local raft = RaftService.GetPlayRaft(player)
		if not root or not raft or player:GetAttribute("InLobby") == true or player:GetAttribute("InCutscene") ~= nil then
			return
		end
		if now - (lastAirDrop[player] or 0) < A.Cooldown or not InventoryService.Remove(player, "SupplyDrop", 1) then
			return
		end
		lastAirDrop[player] = now
		local flat = Vector3.new(root.CFrame.LookVector.X, 0, root.CFrame.LookVector.Z)
		flat = if flat.Magnitude > 0.01 then flat.Unit else Vector3.new(0, 0, -1)
		local spot = Vector3.new(root.Position.X, Config.RAFT_DECK_Y, root.Position.Z) + flat * A.Throw
		local flare = Instance.new("Part")
		flare.Name = "AirDropFlare"
		flare.Shape = Enum.PartType.Ball
		flare.Size = Vector3.new(1, 1, 1)
		flare.Color = Color3.fromRGB(255, 60, 50)
		flare.Material = Enum.Material.Neon
		flare.Anchored = true
		flare.CanCollide = false
		flare.CanQuery = false
		flare.CFrame = CFrame.new(root.Position + Vector3.new(0, 2, 0))
		local smoke = Instance.new("Smoke")
		smoke.Color = Color3.fromRGB(255, 70, 60)
		smoke.Size = 3
		smoke.RiseVelocity = 8
		smoke.Opacity = 0.6
		smoke.Parent = flare
		flare.Parent = workspace
		TweenService:Create(flare, TweenInfo.new(A.FlareSeconds, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { CFrame = CFrame.new(spot + Vector3.new(0, 0.6, 0)) }):Play()
		task.delay(Config.SUPPLY_DROP_FLY_SECONDS / 2 + 4 + 3, function() -- until the crate has landed, plus a moment
			flare:Destroy()
		end)
		carryEvent:FireClient(player, "Let", "SupplyDrop", "Thrown")
		task.delay(A.FlareSeconds, function()
			if raft.Parent then
				CarryService.SupplyDrop(raft, spot)
			else
				InventoryService.Add(player, "SupplyDrop", 1) -- the raft is gone: give it back
			end
		end)
		if A.Scene then
			task.delay(A.FlareSeconds + A.SceneDelay, function()
				if player.Parent == Players and raft.Parent and rootOf(player) then
					local CutsceneService = require(script.Parent:WaitForChild("CutsceneService")) :: any
					CutsceneService.Play({ player }, "AirDrop", CFrame.new(spot))
				end
			end)
		end
	elseif action == "Drop" then
		letGo(player, false)
	elseif action == "Bag" then
		local part = carrying[player]
		if part and toBag(player, part) then
			stopCarry(player)
			carryEvent:FireClient(player, "Let", part:GetAttribute("Item"), "Bag")
		end
	end
end

local function step()
	for player, part in carrying do
		local root = rootOf(player)
		if not part.Parent or not root or player.Parent ~= Players then
			if part.Parent and root == nil then
				layDown(part, part.Position)
			end
			stopCarry(player)
			continue
		end
		local want = aims[player] or (root.Position + root.CFrame.LookVector * Config.CARRY_HOLD_DISTANCE)
		local off = want - root.Position
		if off.Magnitude > Config.CARRY_REACH then
			off = off.Unit * Config.CARRY_REACH
		end
		-- It stops at anything solid you can't walk through (brother A 2026-12-10): a sweep from you to where you aim.
		local blockParams = RaycastParams.new()
		blockParams.FilterType = Enum.RaycastFilterType.Exclude
		blockParams.FilterDescendantsInstances = { player.Character :: Instance, folder }
		blockParams.IgnoreWater = true
		blockParams.RespectCanCollide = true
		local radius = math.clamp(math.min(part.Size.X, part.Size.Y, part.Size.Z) / 2, 0.3, 1.5)
		if off.Magnitude > 0.1 then
			local hit = workspace:Spherecast(root.Position, radius, off, blockParams)
			if hit then
				off = off.Unit * math.max(hit.Distance - 0.05, 0)
			end
		end
		local target = root.Position + off
		target = Vector3.new(target.X, math.max(target.Y, surfaceY() + 1), target.Z) -- floats above the water
		local cf = part.CFrame
		part.CFrame = CFrame.new(cf.Position:Lerp(target, 0.35)) * (cf - cf.Position) * CFrame.Angles(0, 0.03, 0)
	end
	for part, model in stolen do
		if not part.Parent then
			stolen[part] = nil
		elseif not model.Parent then
			CarryService.Release(part, part.Position)
		else
			part.CFrame = model:GetPivot() * CFrame.new(0, 3.2, 0)
		end
	end
end

function CarryService.Init()
	folder = Instance.new("Folder")
	folder.Name = "Loose"
	folder.Parent = workspace
	local remotes = ReplicatedStorage:FindFirstChild("Remotes")
	if not remotes then
		remotes = Instance.new("Folder")
		remotes.Name = "Remotes"
		remotes.Parent = ReplicatedStorage
	end
	carryEvent = Instance.new("RemoteEvent")
	carryEvent.Name = "Carry"
	carryEvent.Parent = remotes
	Players.PlayerRemoving:Connect(function(player)
		-- Cleared a moment later: SaveService's own PlayerRemoving handler reads it for the run snapshot first.
		task.delay(Config.SACK_FORGET_DELAY, function()
			sacks[player] = nil
		end)
	end)
end

function CarryService.Start()
	carryEvent.OnServerEvent:Connect(onRequest)
	RunService.Heartbeat:Connect(step)
	local function watchSack(player: Player)
		showSack(player)
		player:GetAttributeChangedSignal("Item_BigSack"):Connect(function()
			showSack(player) -- a crafted Big Sack: the size goes up
		end)
	end
	Players.PlayerAdded:Connect(watchSack)
	for _, p in Players:GetPlayers() do
		task.spawn(watchSack, p)
	end
	Players.PlayerRemoving:Connect(function(player)
		local part = carrying[player]
		if part and part.Parent then
			layDown(part, part.Position)
		end
		stopCarry(player)
		lastRequest[player] = nil
	end)
	-- Grab things (Config.ITEM_SECTIONS) never go in the backpack: a chest, a reward or a shop that gives one puts it in
	-- your sack, else your hands, else at your feet.
	InventoryService.SetRouter("Grab", function(player: Player, item: string, amount: number): number
		if not rootOf(player) then
			return 0
		end
		CarryService.Stash(player, item, amount)
		return amount
	end)
	-- Net catches (Config.HAND_CATCH) pop up out of the water into your hands (DebrisService drags them to the edge).
	DebrisService.SetDefaultCatch(function(player, item, amount, part)
		CarryService.Give(player, item, amount, part.Position)
		return amount
	end)
	-- Hooked carry-things land in your hands instead of the bag.
	for item in Config.CARRY_ITEMS do
		DebrisService.SetCatchHandler(item, function(player, amount, part)
			CarryService.Give(player, item, amount, part.Position)
			return amount
		end)
	end
	-- Remove loose things of rafts that are gone.
	task.spawn(function()
		while true do
			task.wait(10)
			local rafts = workspace:FindFirstChild("Rafts")
			for _, p in folder:GetChildren() do
				local name = p:GetAttribute("RaftName")
				if typeof(name) == "string" and name ~= "" and not (rafts and rafts:FindFirstChild(name)) then
					p:Destroy()
				end
			end
		end
	end)
end

return CarryService
