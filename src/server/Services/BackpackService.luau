--!strict
-- A backpack on every avatar (brother A 2026-12-10: "make the bag a backpack and give everyone a backpack on avatar,
-- keep sack the same"). Look only: a Studio AI mesh welded to the back of the torso, named "WornBackpack". It shows
-- the best pack you own (Config.BAG_PACKS, found in break-ins): none -> the small starter pack, the School Backpack
-- -> the same pack a bit bigger, the Hiking Pack -> the big green pack. Config.BACKPACK_LOOKS.

local AssetService = game:GetService("AssetService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))

local BackpackService = {}

local L = Config.BACKPACK_LOOKS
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
		end
		cache[look.Mesh] = c
	end
	return if c then c :: MeshPart else nil
end

local function lookFor(player: Player): (any, string)
	local hiking = player:GetAttribute("Item_HikingPack")
	if typeof(hiking) == "number" and hiking > 0 then
		return L.Hiking, "Hiking"
	end
	local school = player:GetAttribute("Item_Backpack")
	if typeof(school) == "number" and school > 0 then
		return L.School, "School"
	end
	return L.Starter, "Starter"
end

local function wear(player: Player)
	local char = player.Character
	local torso = char and (char:FindFirstChild("UpperTorso") or char:FindFirstChild("Torso"))
	if not char or not torso or not torso:IsA("BasePart") then
		return
	end
	local look, kind = lookFor(player)
	local old = char:FindFirstChild("WornBackpack")
	if old and old:GetAttribute("Kind") == kind then
		return
	end
	local t = template(look)
	if not t then
		return
	end
	if old then
		old:Destroy()
	end
	local m = t:Clone()
	m.Name = "WornBackpack"
	m:SetAttribute("Kind", kind)
	local ms = m.MeshSize
	m.Size = ms * (look.Height / math.max(ms.Y, 0.01))
	m.Anchored, m.CanCollide, m.CanQuery, m.CanTouch, m.Massless = false, false, false, false, true
	m.CFrame = torso.CFrame
		* CFrame.new(0, look.Up, torso.Size.Z / 2 + m.Size.Z / 2 * look.Sink)
		* CFrame.Angles(0, math.rad(look.Yaw), 0)
	local weld = Instance.new("WeldConstraint")
	weld.Part0 = torso
	weld.Part1 = m
	weld.Parent = m
	m.Parent = char
end

function BackpackService.Init() end

function BackpackService.Start()
	local function onPlayer(player: Player)
		player.CharacterAppearanceLoaded:Connect(function()
			wear(player)
		end)
		player.CharacterAdded:Connect(function(char)
			char:WaitForChild("HumanoidRootPart", 10)
			task.wait(1) -- after the avatar's clothes and accessories
			wear(player)
		end)
		for _, attr in { "Item_Backpack", "Item_HikingPack" } do
			player:GetAttributeChangedSignal(attr):Connect(function()
				wear(player)
			end)
		end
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
