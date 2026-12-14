--!strict
-- The Axe (ChopService; tool bar key 5). With the Axe out: click (or the phone Chop button) hits the nearest palm in
-- reach, else the nearest building you can break into. The palm shakes on every hit and falls on the last; a little
-- "+3 🌲" pops up and the planks go in your sack. The server checks everything (range, cooldown, which town).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local CollectionService = game:GetService("CollectionService")
local UserInputService = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local HudBus = require(script.Parent:WaitForChild("HudBus"))

local player = Players.LocalPlayer
local remote = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("Chop") :: RemoteEvent
local C = Config.CHOP

local function rootOf(): BasePart?
	local c = player.Character
	local r = c and c:FindFirstChild("HumanoidRootPart")
	return if r and r:IsA("BasePart") then r else nil
end

-- The nearest standing palm in reach, else boards / a window in reach, else the nearest loot spot in reach.
local function target(): Instance?
	local root = rootOf()
	if not root then
		return nil
	end
	local best: Instance? = nil
	local bestD = C.Reach
	for _, palm in CollectionService:GetTagged("ChopPalm") do
		local trunk = palm:FindFirstChild("Trunk")
		if trunk and trunk:IsA("BasePart") and not palm:GetAttribute("Fallen") then
			local d = Vector3.new(trunk.Position.X - root.Position.X, 0, trunk.Position.Z - root.Position.Z).Magnitude
			if d < bestD then
				best, bestD = palm, d
			end
		end
	end
	if best then
		return best
	end
	-- boards / a door / a window (BreakInService) in reach
	local bestB = Config.BREAK_IN.Range
	for _, part in CollectionService:GetTagged("BreakIn") do
		if part:IsA("BasePart") and not part:GetAttribute("Broken") then
			local lp = part.CFrame:PointToObjectSpace(root.Position)
			local h = part.Size / 2
			local out = Vector3.new(math.max(math.abs(lp.X) - h.X, 0), math.max(math.abs(lp.Y) - h.Y, 0), math.max(math.abs(lp.Z) - h.Z, 0)).Magnitude
			if out < bestB then
				best, bestB = part, out
			end
		end
	end
	if best then
		return best
	end
	local spots = workspace:FindFirstChild("LootSpots")
	if spots then
		local bestS = Config.LOOT_PROMPT_DISTANCE
		for _, spot in spots:GetChildren() do
			if spot:IsA("BasePart") and spot:GetAttribute("Looted") ~= true then
				local lp = spot.CFrame:PointToObjectSpace(root.Position)
				local h = spot.Size / 2
				local out = Vector3.new(math.max(math.abs(lp.X) - h.X, 0), math.max(math.abs(lp.Y) - h.Y, 0), math.max(math.abs(lp.Z) - h.Z, 0)).Magnitude
				if out < bestS then
					best, bestS = spot, out
				end
			end
		end
	end
	return best
end

local function axeOut(): boolean
	return HudBus.GetState("Tool") == "Axe"
end

local lastSwing = 0
local function swing()
	if not axeOut() or os.clock() - lastSwing < C.Cooldown or player:GetAttribute("Carrying") ~= nil then
		return
	end
	lastSwing = os.clock()
	require(script.Parent:WaitForChild("ActionAnims")).Swing()
	local t = target()
	if t then
		remote:FireServer("Chop", t)
	end
end

-- Show the axe in your hand while it is the picked tool (the crew sees it too).
local holding = false
HudBus.StateChanged:Connect(function(key: string)
	if key == "Tool" and axeOut() ~= holding then
		holding = axeOut()
		remote:FireServer("Hold", holding)
	end
end)
player.CharacterAdded:Connect(function()
	if holding then
		task.wait(1)
		remote:FireServer("Hold", true)
	end
end)

UserInputService.InputBegan:Connect(function(input: InputObject, processed: boolean)
	if processed then
		return
	end
	if input.UserInputType == Enum.UserInputType.MouseButton1 then -- controllers: R2 -> "Main" (Gamepad.client)
		swing()
	end
end)
HudBus.RegisterAction("Chop", function(down: boolean)
	if down then
		swing()
	end
end)

-- A palm shakes when hit (every client sees it).
local function watch(palm: Instance)
	palm:GetAttributeChangedSignal("HitCount"):Connect(function()
		local look = palm:FindFirstChild("Look")
		if not (look and look:IsA("BasePart")) or palm:GetAttribute("Fallen") then
			return
		end
		local cf = look.CFrame
		local t = TweenService:Create(look, TweenInfo.new(0.07, Enum.EasingStyle.Sine, Enum.EasingDirection.Out, 1, true), { CFrame = cf * CFrame.Angles(math.rad(4), 0, math.rad(3)) })
		t:Play()
	end)
end
CollectionService:GetInstanceAddedSignal("ChopPalm"):Connect(watch)
for _, p in CollectionService:GetTagged("ChopPalm") do
	watch(p)
end

-- Boards / glass hit (BreakInService "BreakHits"): a few chips or shards pop off it, seen by everyone near.
local function chips(part: Instance)
	part:GetAttributeChangedSignal("BreakHits"):Connect(function()
		if not part:IsA("BasePart") then
			return
		end
		local glass = part:GetAttribute("Kind") == "Glass"
		for _ = 1, 5 do
			local c = Instance.new("Part")
			c.Size = if glass then Vector3.new(0.3, 0.3, 0.05) else Vector3.new(0.4, 0.15, 0.25)
			c.Color = if glass then Color3.fromRGB(190, 230, 255) else Color3.fromRGB(205, 160, 105)
			c.Material = if glass then Enum.Material.Glass else Enum.Material.Wood
			c.Transparency = if glass then 0.3 else 0
			c.CanCollide, c.CanQuery, c.CanTouch, c.Massless = false, false, false, true
			c.CFrame = part.CFrame * CFrame.new(math.random(-10, 10) / 10, math.random(-10, 10) / 10, 0)
			c.AssemblyLinearVelocity = Vector3.new(math.random(-12, 12), math.random(8, 18), math.random(-12, 12))
			c.AssemblyAngularVelocity = Vector3.new(math.random(-20, 20), math.random(-20, 20), 0)
			c.Parent = workspace
			game:GetService("Debris"):AddItem(c, 0.9)
		end
	end)
end
CollectionService:GetInstanceAddedSignal("BreakIn"):Connect(chips)
for _, p in CollectionService:GetTagged("BreakIn") do
	chips(p)
end

-- "+3 🌲" over the fallen palm.
remote.OnClientEvent:Connect(function(action: string, palm: Instance?)
	if action ~= "Chopped" or not palm then
		return
	end
	local trunk = palm:FindFirstChild("Trunk")
	if not (trunk and trunk:IsA("BasePart")) then
		return
	end
	local tag = Instance.new("BillboardGui")
	tag.Size = UDim2.fromOffset(120, 50)
	tag.StudsOffset = Vector3.new(0, 4, 0)
	tag.AlwaysOnTop = true
	tag.Adornee = trunk
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.LuckiestGuy
	label.TextScaled = true
	label.TextColor3 = Color3.fromRGB(255, 225, 120)
	label.TextStrokeTransparency = 0
	label.Text = `+{C.Planks} 🌲`
	label.Parent = tag
	tag.Parent = player:WaitForChild("PlayerGui")
	TweenService:Create(tag, TweenInfo.new(1.4), { StudsOffset = Vector3.new(0, 8, 0) }):Play()
	TweenService:Create(label, TweenInfo.new(1.4), { TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
	task.delay(1.5, function()
		tag:Destroy()
	end)
end)
