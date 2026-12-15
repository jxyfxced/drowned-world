--!strict
-- A backpack on every avatar (brother A 2026-12-10: "make the bag a backpack and give everyone a backpack on avatar,
-- keep sack the same"; then "it's one backpack ... just normal"). Look only: a Model "WornBackpack" in the character
-- (Config.BACKPACK_LOOK mesh + Config.BACKPACK_FIT). It grows in slots with your class level (InventoryService.Slots).
-- 2026-12-12 ("make backpacks actually fit and feel more realistic"): sized to the torso of any body (R15/R6, Rthro,
-- tall/short/wide), snug on the upper back, nudged out past back accessories and long hair, shoulder straps over to
-- the chest, a chest strap + buckle and a top handle. Bigger per tier (class level). The pack hangs on a Weld whose
-- rest pose is the "BaseC0" attribute; BackpackSway.client (tag "WornBackpack") springs it from there on every client.

local AssetService = game:GetService("AssetService")
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local LookRetry = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("LookRetry"))

local BackpackService = {}

local LOOK = Config.BACKPACK_LOOK
local FIT = Config.BACKPACK_FIT
local cache: { [string]: MeshPart | false } = {}

local function template(look: any): MeshPart?
	local c = cache[look.Mesh]
	if c == nil then
		local ok, m = pcall(function()
			return AssetService:CreateMeshPartAsync(Content.fromUri("rbxassetid://" .. look.Mesh), { CollisionFidelity = Enum.CollisionFidelity.Box })
		end)
		if ok and m then
			m.TextureContent = Content.fromUri("rbxassetid://" .. look.Texture)
			c = m
		else
			c = false
			LookRetry.Later("Bag" .. look.Mesh, function() -- try again later (a new asset can still be processing)
				if cache[look.Mesh] == false then
					cache[look.Mesh] = nil
				end
			end)
		end
		cache[look.Mesh] = c
	end
	return if c then c :: MeshPart else nil
end

local function tier(player: Player): number
	local slots = player:GetAttribute("BagSlots")
	local t = 1
	if typeof(slots) == "number" then
		for i, n in Config.BACKPACK_LEVEL_SLOTS do
			if slots >= n then
				t = i
			end
		end
	end
	return math.min(t, #FIT.TierScale)
end

-- Worn on the head (hair, hats): their boxes are loose, so they only nudge the pack a little (it presses the hair flat).
local HEAD_TYPES = {
	[Enum.AccessoryType.Hair] = true,
	[Enum.AccessoryType.Hat] = true,
	[Enum.AccessoryType.Face] = true,
	[Enum.AccessoryType.Eyebrow] = true,
	[Enum.AccessoryType.Eyelash] = true,
}

-- How far behind the back (torso space, +Z = back) anything worn reaches inside the pack's outline.
-- Returns (back accessories / clothing, hair and hats).
local function accessoryBack(char: Model, torso: BasePart, halfW: number, yTop: number, yBot: number): (number, number)
	local most, hair = -math.huge, -math.huge
	for _, acc in char:GetChildren() do
		if acc:IsA("Accessory") then
			local h = acc:FindFirstChild("Handle")
			if h and h:IsA("BasePart") then
				local rel = torso.CFrame:ToObjectSpace(h.CFrame)
				local s = h.Size / 2
				-- the handle's box in torso space (axis-aligned bounds of its 8 corners)
				local ex = math.abs(rel.RightVector.X) * s.X + math.abs(rel.UpVector.X) * s.Y + math.abs(rel.LookVector.X) * s.Z
				local ey = math.abs(rel.RightVector.Y) * s.X + math.abs(rel.UpVector.Y) * s.Y + math.abs(rel.LookVector.Y) * s.Z
				local ez = math.abs(rel.RightVector.Z) * s.X + math.abs(rel.UpVector.Z) * s.Y + math.abs(rel.LookVector.Z) * s.Z
				local p = rel.Position
				if p.X - ex < halfW and p.X + ex > -halfW and p.Y - ey < yTop and p.Y + ey > yBot then
					if HEAD_TYPES[acc.AccessoryType] then
						hair = math.max(hair, p.Z + ez)
					else
						most = math.max(most, p.Z + ez)
					end
				end
			end
		end
	end
	return most, hair
end

local function strapPart(name: string, size: Vector3, cf: CFrame, color: Color3, torso: BasePart, parent: Instance)
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.Color = color
	p.Material = Enum.Material.Fabric
	p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.Massless = false, false, false, false, true
	p.CastShadow = false
	p.CFrame = torso.CFrame * cf
	local w = Instance.new("WeldConstraint")
	w.Part0, w.Part1 = torso, p
	w.Parent = p
	p.Parent = parent
	return p
end

local function wear(player: Player)
	local char = player.Character
	if not char then
		return
	end
	local upper = char:FindFirstChild("UpperTorso")
	local r6 = upper == nil
	local torso = upper or char:FindFirstChild("Torso")
	if not torso or not torso:IsA("BasePart") then
		return
	end
	local t = template(LOOK)
	if not t or char.Parent == nil then
		return
	end
	local old = char:FindFirstChild("WornBackpack")
	if old then
		old:Destroy()
	end

	local T = torso.Size
	local backH = if r6 then T.Y * FIT.R6Back else T.Y
	local bs = math.clamp(backH / 1.6, 0.4, 3) -- body scale (1 = a classic R15 upper torso)
	local ms = t.MeshSize
	local h = backH * FIT.HeightToTorso * FIT.TierScale[tier(player)]
	local k = h / math.max(ms.Y, 0.01)
	local maxW = T.X * FIT.MaxWidthToTorso * math.min(FIT.TierScale[tier(player)], 1.1)
	if ms.X * k > maxW then
		k = maxW / math.max(ms.X, 0.01)
	end
	local size = ms * k

	local model = Instance.new("Model")
	model.Name = "WornBackpack"
	local m = t:Clone()
	m.Name = "Pack"
	m.Size = size
	m.Anchored, m.CanCollide, m.CanQuery, m.CanTouch, m.Massless = false, false, false, false, true

	-- Vertical: top just under the shoulder line (R6: the top of the Torso).
	local yTop = T.Y / 2 - FIT.TopDrop * bs
	local cy = yTop - size.Y / 2
	-- Depth: back panel pressed into the torso, or just clear of a back accessory / long hair.
	local inner = T.Z / 2 - FIT.Overlap * bs
	local acc, hair = accessoryBack(char, torso, size.X / 2, yTop, yTop - size.Y)
	if hair > inner then
		inner = math.min(hair, T.Z / 2 + FIT.HairNudge * bs)
	end
	if acc > inner then
		inner = math.max(inner, math.min(acc + FIT.AccessoryGap * bs, T.Z / 2 + FIT.MaxNudge * bs))
	end
	local cz = inner + size.Z * (0.5 - FIT.MeshSlack)
	local base = CFrame.new(0, cy, cz) * CFrame.Angles(0, math.rad(LOOK.Yaw), 0)

	m.CFrame = torso.CFrame * base
	local weld = Instance.new("Weld")
	weld.Name = "PackWeld"
	weld.Part0, weld.Part1 = torso, m
	weld.C0 = base
	weld.Parent = m
	m:SetAttribute("BaseC0", base)
	m:SetAttribute("PivotY", size.Y / 2) -- sway pivots at the top, where the straps hold it
	m:SetAttribute("BodyScale", bs)
	m.Parent = model
	model.PrimaryPart = m

	-- (The mesh has its own top handle, zip pockets and side straps.)
	-- Shoulder straps: over the top of each shoulder and down the chest; a chest strap with a buckle joins them.
	local sw = T.X * 0.15 -- strap width
	local th = 0.07 * bs -- strap thickness
	local sx = T.X * 0.25
	local front = T.Y * 0.62
	local zf = -(T.Z / 2 + th / 2 - th * 0.35)
	local yShoulder = T.Y / 2 + th / 2 - th * 0.35
	local backReach = math.max(cz - size.Z * 0.25, T.Z / 2)
	for _, side in { -1, 1 } do
		local x = sx * side
		local zMid = (backReach + zf) / 2
		strapPart("StrapTop", Vector3.new(sw, th, backReach - zf + th), CFrame.new(x, yShoulder, zMid), FIT.StrapColor, torso, model)
		strapPart("StrapFront", Vector3.new(sw, front, th), CFrame.new(x, T.Y / 2 - front / 2, zf), FIT.StrapColor, torso, model)
	end
	local yChest = T.Y / 2 - front * 0.55
	strapPart("ChestStrap", Vector3.new(sx * 2 + sw, th * 0.9, th), CFrame.new(0, yChest, zf - th * 0.6), FIT.StrapColor, torso, model)
	strapPart("Buckle", Vector3.new(sw * 1.1, sw * 0.7, th * 1.4), CFrame.new(0, yChest, zf - th * 1.1), FIT.BuckleColor, torso, model).Material =
		Enum.Material.SmoothPlastic

	CollectionService:AddTag(m, "WornBackpack")
	model.Parent = char
end

function BackpackService.Init() end

function BackpackService.Start()
	local function onPlayer(player: Player)
		local pending = false
		local function refit()
			if pending then
				return
			end
			pending = true
			task.delay(0.4, function() -- one refit for a burst of changes (accessories load in a row)
				pending = false
				wear(player)
			end)
		end
		player.CharacterAppearanceLoaded:Connect(refit)
		player.CharacterAdded:Connect(function(char)
			char:WaitForChild("HumanoidRootPart", 10)
			task.wait(1) -- after the avatar's clothes and accessories
			wear(player)
			char.ChildAdded:Connect(function(c)
				if c:IsA("Accessory") then
					refit()
				end
			end)
			char.ChildRemoved:Connect(function(c)
				if c:IsA("Accessory") then
					refit()
				end
			end)
			local torso = char:FindFirstChild("UpperTorso") or char:FindFirstChild("Torso")
			if torso and torso:IsA("BasePart") then
				torso:GetPropertyChangedSignal("Size"):Connect(refit) -- body scale changed
			end
		end)
		player:GetAttributeChangedSignal("BagSlots"):Connect(refit) -- a new backpack tier
		if player.Character then
			task.spawn(wear, player)
		end
	end
	Players.PlayerAdded:Connect(onPlayer)
	for _, p in Players:GetPlayers() do
		onPlayer(p)
	end
end

return BackpackService
