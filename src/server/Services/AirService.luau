--!strict
-- Air underwater (brother A 2026-12-09: "a lot more drowned ... learn underwater games"; research
-- study-underwater-chests-npcs.md: Raft / Subnautica style, gentle for kids). With your head in the water your air
-- goes down (faster deeper, Config.AIR_DEEP); at the surface it fills in AIR_REFILL_SECONDS. With none left you lose
-- AIR_DROWN_DAMAGE health a second, never an instant death, so there's always time to swim up.
-- Player attributes (the HUD reads them): Air (seconds left), AirMax. Air Tanks (Hank's shop) add AIR_TANK_SECONDS.
-- Diving (2026-12-11): also Underwater (head in the sea) and Scuba (owns Scuba Gear: air goes Config.DIVE.ScubaDrain
-- times slower; Dive.client swims Config.DIVE.ScubaSwim faster). Scuba Gear is worn as soon as you own it: a tank on
-- the back and a mask on the face (model "ScubaLook" in the character, plain welded parts, everyone sees it).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local InventoryService = require(script.Parent:WaitForChild("InventoryService"))

local AirService = {}

-- In a movie or just spawned: no harm (GearService.IsSafe; brother A 2026-12-11 "nothing should be able to harm you
-- 15s in"). Required lazily: GearService loads after this service.
local function safe(hum: Humanoid): boolean
	local player = Players:GetPlayerFromCharacter(hum.Parent)
	return player ~= nil and (require(script.Parent:WaitForChild("GearService")) :: any).IsSafe(player)
end

local function surfaceY(): number
	return Config.RAFT_DECK_Y + Config.WATER_SURFACE_OFFSET
end

local function headInWater(head: BasePart): boolean
	local p = head.Position
	local ok, mats = pcall(function()
		return workspace.Terrain:ReadVoxels(Region3.new(p - Vector3.new(2, 2, 2), p + Vector3.new(2, 2, 2)):ExpandToGrid(4), 4)
	end)
	return ok and mats[1] and mats[1][1] and mats[1][1][1] == Enum.Material.Water and p.Y < surfaceY() - 0.6 or false
end

function AirService.MaxAir(player: Player): number
	local tanks = math.min(InventoryService.Get(player, "AirTank"), Config.AIR_TANK_MAX)
	return Config.AIR_SECONDS + tanks * Config.AIR_TANK_SECONDS
end

-- Give air back (SwimService: air vents' bubbles). The tick below carries on from the attribute.
function AirService.AddAir(player: Player, seconds: number)
	local max = AirService.MaxAir(player)
	local air = (player:GetAttribute("Air") :: number?) or max
	local new = math.min(max, air + seconds)
	if new > air then
		player:SetAttribute("Air", math.floor(new * 10 + 0.5) / 10)
	end
end

function AirService.HasScuba(player: Player): boolean
	return InventoryService.Get(player, "ScubaGear") > 0
end

-- The worn look: a yellow tank with a black valve and straps on the back, a mask with a blue glass on the face.
local function weldPart(model: Model, to: BasePart, name: string, size: Vector3, offset: CFrame, color: Color3,
	material: Enum.Material, shape: Enum.PartType?): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.Color = color
	p.Material = material
	if shape then
		p.Shape = shape
	end
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.Massless = true
	p.CastShadow = false
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.CFrame = to.CFrame * offset
	local w = Instance.new("WeldConstraint")
	w.Part0 = to
	w.Part1 = p
	w.Parent = p
	p.Parent = model
	return p
end

local function addLook(char: Model)
	local torso = (char:FindFirstChild("UpperTorso") or char:FindFirstChild("Torso")) :: BasePart?
	local head = char:FindFirstChild("Head") :: BasePart?
	if not torso or not head then
		return
	end
	local model = Instance.new("Model")
	model.Name = "ScubaLook"
	local yellow, black, metal = Color3.fromRGB(255, 200, 40), Color3.fromRGB(30, 32, 40), Color3.fromRGB(200, 205, 215)
	local back = torso.Size.Z / 2 + 0.42
	local up = CFrame.Angles(0, 0, math.rad(90)) -- a Cylinder runs along X: stand it up
	weldPart(model, torso, "Tank", Vector3.new(torso.Size.Y * 1.1, 0.8, 0.8), CFrame.new(0, 0.05, back) * up, yellow, Enum.Material.SmoothPlastic, Enum.PartType.Cylinder)
	weldPart(model, torso, "TankTop", Vector3.new(0.16, 0.7, 0.7), CFrame.new(0, torso.Size.Y * 0.55 + 0.1, back) * up, metal, Enum.Material.Metal, Enum.PartType.Cylinder)
	weldPart(model, torso, "Valve", Vector3.new(0.3, 0.26, 0.26), CFrame.new(0, torso.Size.Y * 0.55 + 0.32, back) * up, black, Enum.Material.SmoothPlastic, Enum.PartType.Cylinder)
	for _, x in { -0.45, 0.45 } do
		weldPart(model, torso, "Strap", Vector3.new(0.18, torso.Size.Y * 0.95, torso.Size.Z + 0.12), CFrame.new(x * torso.Size.X / 2 + x * 0.1, 0, 0), black, Enum.Material.Fabric)
	end
	local front = -(head.Size.Z / 2 + 0.06)
	local eyes = head.Size.Y * 0.12
	weldPart(model, head, "MaskRim", Vector3.new(head.Size.X * 0.9, head.Size.Y * 0.42, 0.14), CFrame.new(0, eyes, front), black, Enum.Material.SmoothPlastic)
	local glass = weldPart(model, head, "MaskGlass", Vector3.new(head.Size.X * 0.74, head.Size.Y * 0.3, 0.06), CFrame.new(0, eyes, front - 0.06), Color3.fromRGB(120, 220, 255), Enum.Material.Glass)
	glass.Transparency = 0.35
	weldPart(model, head, "MaskStrap", Vector3.new(head.Size.X + 0.08, 0.16, head.Size.Z + 0.08), CFrame.new(0, eyes, 0), black, Enum.Material.Fabric)
	weldPart(model, head, "Snorkel", Vector3.new(0.16, head.Size.Y * 0.95, 0.16), CFrame.new(head.Size.X / 2 + 0.1, head.Size.Y * 0.3, 0), yellow, Enum.Material.SmoothPlastic)
	model.Parent = char
end

local function syncLook(player: Player, char: Model, on: boolean)
	if player:GetAttribute("Scuba") ~= (if on then true else nil) then
		player:SetAttribute("Scuba", if on then true else nil)
	end
	local look = char:FindFirstChild("ScubaLook")
	if on and not look then
		addLook(char)
	elseif not on and look then
		look:Destroy()
	end
end

local function tick(dt: number)
	for _, player in Players:GetPlayers() do
		local char = player.Character
		local head = char and char:FindFirstChild("Head") :: BasePart?
		local hum = char and char:FindFirstChildOfClass("Humanoid")
		if not head or not hum or hum.Health <= 0 then
			if player:GetAttribute("Underwater") ~= nil then
				player:SetAttribute("Underwater", nil) -- dead or no body: not under water (the HUD stops warning)
			end
			continue
		end
		local max = AirService.MaxAir(player)
		local air = (player:GetAttribute("Air") :: number?) or max
		local scuba = AirService.HasScuba(player)
		syncLook(player, char :: Model, scuba)
		if player:GetAttribute("InSubmarine") == true then
			if player:GetAttribute("Underwater") ~= nil then
				player:SetAttribute("Underwater", nil)
			end
			if player:GetAttribute("AirMax") ~= max then
				player:SetAttribute("AirMax", max)
			end
			if player:GetAttribute("Air") ~= max then
				player:SetAttribute("Air", max)
			end
			continue
		end
		local under = headInWater(head)
		if player:GetAttribute("Underwater") ~= (if under then true else nil) then
			player:SetAttribute("Underwater", if under then true else nil)
		end
		if under then
			local depth = surfaceY() - head.Position.Y
			local rate = 1
			for _, step in Config.AIR_DEEP do
				if depth >= step.Depth then
					rate = step.Rate
				end
			end
			if scuba then
				rate /= Config.DIVE.ScubaDrain
			end
			air = math.max(0, air - dt * rate)
			if air <= 0 and not safe(hum) then
				player:SetAttribute("HurtBy", "Drown") -- Downed.client shows why you went down
				player:SetAttribute("HurtAt", workspace:GetServerTimeNow())
				hum:TakeDamage(Config.AIR_DROWN_DAMAGE * dt)
			end
		else
			air = math.min(max, air + dt * max / Config.AIR_REFILL_SECONDS)
		end
		if player:GetAttribute("AirMax") ~= max then
			player:SetAttribute("AirMax", max)
		end
		-- Round so we don't send a change every tick for nothing.
		local shown = math.floor(air * 10 + 0.5) / 10
		if player:GetAttribute("Air") ~= shown then
			player:SetAttribute("Air", shown)
		end
	end
end

function AirService.Init() end

function AirService.Start()
	task.spawn(function()
		while true do
			local t0 = os.clock()
			task.wait(Config.AIR_TICK)
			tick(os.clock() - t0)
		end
	end)
	Players.PlayerAdded:Connect(function(p)
		p.CharacterAdded:Connect(function()
			p:SetAttribute("Air", AirService.MaxAir(p))
			p:SetAttribute("Underwater", nil)
		end)
	end)
end

return AirService
