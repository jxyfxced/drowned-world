--!strict
-- The throw net (the "Hook" tool slot; brother A 2026-12-10: "you don't use hook, find something like a harpoon but
-- not that, something we can add to story"). Rosa's cast net from the bait shop: a yellow circle shows where it will
-- land (PC: where the mouse points on the water; phones: the spot with the most junk in reach). Click / F / the
-- Throw button throws it; it flies out, spreads, and everything inside the circle is pulled in together
-- (DebrisService "Net": the server picks what is inside and pulls it).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local TapTarget = require(script.Parent:WaitForChild("TapTarget"))
local ActionAnims = require(script.Parent:WaitForChild("ActionAnims"))
local requestEvent = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("DebrisRequest") :: RemoteEvent

local HudBus = require(script.Parent:WaitForChild("HudBus"))

local player = Players.LocalPlayer
local camera = workspace.CurrentCamera
local debrisFolder = workspace:WaitForChild("FloatingDebris")

local SURFACE = Config.RAFT_DECK_Y + 0.15 -- the terrain sea rounds up to the deck's middle (y 0): the disc lies on it
local NET_TEXTURE = "rbxassetid://13537433913" -- diamond net mesh ("Fishing Net", ILOVEBO0OPBS, decal 13537433945)
local RING = Color3.fromRGB(255, 225, 110)

local aimAt: Vector3? = nil
local lastThrow = 0

local gui = Instance.new("ScreenGui")
gui.Name = "Hook"
gui.ResetOnSpawn = false
gui.Parent = player:WaitForChild("PlayerGui")

local toast = Instance.new("TextLabel")
toast.AnchorPoint = Vector2.new(0.5, 1)
toast.Position = UDim2.new(0.5, 0, 1, -158)
toast.Size = UDim2.fromOffset(260, 30)
toast.BackgroundTransparency = 1
toast.TextColor3 = Color3.fromRGB(255, 230, 120)
toast.TextStrokeTransparency = 0.2
toast.Font = Enum.Font.FredokaOne
toast.TextScaled = true
toast.Visible = false
toast.Parent = gui

local toastToken = 0
local function showToast(text: string)
	toastToken += 1
	local mine = toastToken
	toast.Text = text
	toast.Visible = true
	task.delay(1.6, function()
		if toastToken == mine then
			toast.Visible = false
		end
	end)
end

-- The aim circle on the water: a flat disc with the net pattern and a brighter rim.
local function disc(name: string, radius: number, transparency: number): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Shape = Enum.PartType.Cylinder
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Size = Vector3.new(0.12, radius * 2, radius * 2)
	p.Color = RING
	p.Material = Enum.Material.SmoothPlastic
	p.Transparency = transparency
	return p
end

local aimFolder = Instance.new("Folder")
aimFolder.Name = "NetAim"
local aimDisc = disc("Aim", Config.NET_RADIUS, 0.82)
aimDisc.Parent = aimFolder
local rim = disc("Rim", Config.NET_RADIUS + 0.35, 0.55)
rim.Size = Vector3.new(0.08, (Config.NET_RADIUS + 0.35) * 2, (Config.NET_RADIUS + 0.35) * 2)
rim.Parent = aimFolder
local pattern = Instance.new("Decal")
pattern.Texture = NET_TEXTURE
pattern.Face = Enum.NormalId.Right
pattern.Color3 = Color3.fromRGB(255, 240, 190)
pattern.Transparency = 0.35
pattern.Parent = aimDisc

local marks: { Highlight } = {}
for i = 1, Config.NET_MAX do
	local h = Instance.new("Highlight")
	h.FillTransparency = 0.6
	h.FillColor = RING
	h.OutlineColor = Color3.fromRGB(255, 255, 255)
	h.DepthMode = Enum.HighlightDepthMode.Occluded
	marks[i] = h
end

local function rootPart(): BasePart?
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	return if root and root:IsA("BasePart") then root else nil
end

local function holdingNet(): boolean
	return HudBus.GetState("Tool") == "Hook"
end

local function flatClamp(from: Vector3, to: Vector3): Vector3
	local flat = Vector3.new(to.X - from.X, 0, to.Z - from.Z)
	if flat.Magnitude > Config.NET_RANGE then
		flat = flat.Unit * Config.NET_RANGE
	end
	return Vector3.new(from.X + flat.X, SURFACE, from.Z + flat.Z)
end

local function inside(centre: Vector3): { BasePart }
	local list = {}
	for _, child in debrisFolder:GetChildren() do
		if child:IsA("BasePart") and child:GetAttribute("HookedBy") == nil then
			local d = Vector3.new(child.Position.X - centre.X, 0, child.Position.Z - centre.Z).Magnitude
			if d <= Config.NET_RADIUS then
				table.insert(list, child)
			end
		end
	end
	return list
end

-- Phones: the spot (centred on a piece of junk in reach) that would catch the most.
local function bestSpot(from: Vector3): Vector3?
	local best: Vector3? = nil
	local bestN, bestD = 0, math.huge
	for _, child in debrisFolder:GetChildren() do
		if child:IsA("BasePart") and child:GetAttribute("HookedBy") == nil then
			local d = Vector3.new(child.Position.X - from.X, 0, child.Position.Z - from.Z).Magnitude
			if d <= Config.NET_RANGE then
				local spot = Vector3.new(child.Position.X, SURFACE, child.Position.Z)
				local n = #inside(spot)
				if n > bestN or (n == bestN and d < bestD) then
					best, bestN, bestD = spot, n, d
				end
			end
		end
	end
	return best
end

local waterParams = RaycastParams.new()
waterParams.FilterType = Enum.RaycastFilterType.Include
waterParams.FilterDescendantsInstances = { debrisFolder }

local function hideAim()
	aimFolder.Parent = nil
	for _, h in marks do
		h.Parent = nil
	end
end

local function updateAim()
	aimAt = nil
	local root = rootPart()
	if not holdingNet() or not root or player:GetAttribute("Carrying") ~= nil or player:GetAttribute("InCutscene") ~= nil then
		hideAim()
		return
	end
	local spot: Vector3? = nil
	if HudBus.AutoAim() then
		spot = bestSpot(root.Position)
	else
		local mouse = UserInputService:GetMouseLocation()
		local ray = camera:ViewportPointToRay(mouse.X, mouse.Y)
		local hit = workspace:Raycast(ray.Origin, ray.Direction * 500, waterParams)
		if hit then
			spot = hit.Instance.Position
		elseif ray.Direction.Y < -0.01 then
			local t = (SURFACE - ray.Origin.Y) / ray.Direction.Y
			spot = ray.Origin + ray.Direction * t
		end
	end
	if not spot then
		hideAim()
		return
	end
	local at = flatClamp(root.Position, spot)
	aimAt = at
	local cf = CFrame.new(at + Vector3.new(0, 0.15, 0)) * CFrame.Angles(0, 0, math.rad(90))
	aimDisc.CFrame = cf
	rim.CFrame = cf * CFrame.new(-0.03, 0, 0)
	aimFolder.Parent = workspace
	local list = inside(at)
	for i, h in marks do
		local p = list[i]
		h.Adornee = p
		h.Parent = if p then p else nil
	end
end

-- The net you see fly: out in an arc while it opens, a moment on the water, then back to you.
local function flyNet(to: Vector3)
	local root = rootPart()
	if not root then
		return
	end
	local net = disc("ThrownNet", 1, 0.25)
	net.Color = Color3.fromRGB(225, 205, 160)
	net.Material = Enum.Material.Fabric
	local d = pattern:Clone()
	d.Transparency = 0
	d.Color3 = Color3.fromRGB(90, 70, 40)
	d.Parent = net
	local back = d:Clone()
	back.Face = Enum.NormalId.Left
	back.Parent = net
	local from = root.Position + Vector3.new(0, 1.5, 0)
	net.CFrame = CFrame.new(from) * CFrame.Angles(0, 0, math.rad(90))
	net.Parent = workspace
	local hand = Instance.new("Attachment")
	hand.Parent = root
	local tip = Instance.new("Attachment")
	tip.Parent = net
	local rope = Instance.new("Beam")
	rope.Attachment0 = hand
	rope.Attachment1 = tip
	rope.Width0, rope.Width1 = 0.12, 0.12
	rope.FaceCamera = true
	rope.Color = ColorSequence.new(Color3.fromRGB(225, 210, 170))
	rope.CurveSize0 = 3
	rope.Parent = net
	local fly = Config.NET_FLY_SECONDS
	local t0 = os.clock()
	local conn: RBXScriptConnection
	conn = RunService.RenderStepped:Connect(function()
		local a = math.min(1, (os.clock() - t0) / fly)
		local p = from:Lerp(to, a) + Vector3.new(0, math.sin(a * math.pi) * 6, 0)
		local r = 1 + (Config.NET_RADIUS - 1) * a
		net.Size = Vector3.new(0.12, r * 2, r * 2)
		net.CFrame = CFrame.new(p) * CFrame.Angles(0, a * 3, 0) * CFrame.Angles(0, 0, math.rad(90))
		if a >= 1 then
			conn:Disconnect()
			-- On the water a blink, then the yank: the player hauls hard (fast Reel pull, body snaps back, camera kick)
			-- and the net cinches shut and shoots home with the same speed curve the server pulls the catch with.
			task.delay(Config.NET_HAUL_DELAY, function()
				ActionAnims.Stop("Throw", 0.08) -- the throw hands straight over to the pull (no half-and-half blend)
				ActionAnims.Play("Reel", Config.NET_HAUL_ANIM_SPEED)
				ActionAnims.LeanBack(Config.NET_HAUL_LEAN)
				ActionAnims.Kick(Config.NET_HAUL_KICK)
				local t1 = os.clock()
				local haul: RBXScriptConnection
				haul = RunService.RenderStepped:Connect(function(dt)
					local now = rootPart()
					local home = (if now then now.Position else from) + Vector3.new(0, 1, 0)
					local a = math.clamp((os.clock() - t1) / Config.NET_YANK_RAMP, 0, 1)
					local speed = Config.NET_YANK_START + (Config.NET_YANK_MAX - Config.NET_YANK_START) * (1 - (1 - a) ^ 3)
					local gap = home - net.Position
					local step = math.min(speed * dt, gap.Magnitude)
					local p = if gap.Magnitude > 0.01 then net.Position + gap.Unit * step else home
					-- cinch: the circle draws shut fast as the yank starts
					local shut = math.clamp((os.clock() - t1) / 0.18, 0, 1)
					local r = Config.NET_RADIUS + (0.75 - Config.NET_RADIUS) * (1 - (1 - shut) ^ 2)
					net.Size = Vector3.new(0.12, r * 2, r * 2)
					net.CFrame = CFrame.new(p) * CFrame.Angles(0, 0, math.rad(90))
					if (home - p).Magnitude <= 1.5 or os.clock() - t1 > 3 or not net.Parent then
						haul:Disconnect()
						net:Destroy()
						hand:Destroy()
					end
				end)
			end)
		end
	end)
end

local function throw()
	if not aimAt or os.clock() - lastThrow < Config.NET_COOLDOWN then
		return
	end
	lastThrow = os.clock()
	local at = aimAt
	-- face the spot first, so the net flies out in front of you (it used to fly out sideways or behind)
	local root = rootPart()
	if root then
		root.CFrame = CFrame.lookAt(root.Position, Vector3.new(at.X, root.Position.Y, at.Z))
	end
	requestEvent:FireServer("Net", at)
	ActionAnims.Play("Throw", 1.4)
	flyNet(at)
end

local function lootUnderMouse(): boolean
	local loose = workspace:FindFirstChild("Loose")
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not loose or not root then
		return false
	end
	local m = UserInputService:GetMouseLocation()
	local ray = workspace.CurrentCamera:ViewportPointToRay(m.X, m.Y)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { loose }
	local hit = workspace:Raycast(ray.Origin, ray.Direction * 200, params)
	return hit ~= nil and (hit.Position - root.Position).Magnitude <= Config.CARRY_REACH + 2
end

UserInputService.InputBegan:Connect(function(input, processed)
	if processed then
		return
	end
	local key = input.KeyCode == Enum.KeyCode.F or input.UserInputType == Enum.UserInputType.MouseButton1
	if input.UserInputType == Enum.UserInputType.MouseButton1 and (lootUnderMouse() or TapTarget.PromptAt(UserInputService:GetMouseLocation()) ~= nil) then
		return -- a click on food / loot on the deck picks it up (Carry.client), it doesn't throw the net
	end
	if key and holdingNet() and player:GetAttribute("Carrying") == nil then
		throw()
	end
end)

-- Show the net in your hand while it is the picked tool (the crew sees it too; DebrisService "Hold").
-- The net is the tool you start with (Toolbar sets it before this script listens), so check once at the start too.
local holding = false
local function syncHold()
	if holdingNet() ~= holding then
		holding = holdingNet()
		requestEvent:FireServer("Hold", holding)
	end
end
HudBus.StateChanged:Connect(function(key: string)
	if key == "Tool" then
		syncHold()
	end
end)
syncHold()
player.CharacterAdded:Connect(function()
	task.wait(1)
	if holding then
		requestEvent:FireServer("Hold", true)
	end
end)

-- Mobile "Throw" button (MobileHud.client.luau): same as F.
HudBus.RegisterAction("Hook", function(down: boolean)
	if down and aimAt then
		throw()
	elseif down then
		showToast("No junk close enough")
	end
end)

RunService.RenderStepped:Connect(updateAim)

requestEvent.OnClientEvent:Connect(function(action: string, a: any, b: any)
	if action == "Caught" and (a == "Seagull" or a == "Bottle" or a == "Jelly") then
		return -- Pet.client.luau shows the rescue; Bottle.client.luau shows the note; SeaEvents.client the jelly's coins
	elseif action == "Caught" and Config.DRINK_ITEMS[a] then
		local info = Config.DRINK_ITEMS[a]
		showToast(`{info.Icon} {info.Title}  +{info.Thirst}`)
	elseif action == "Caught" and Config.FLOAT_FOOD_ITEMS[a] then
		local info = Config.FLOAT_FOOD_ITEMS[a]
		showToast(`{info.Icon} Yum! {info.Title}`)
	elseif action == "Caught" then
		local total = player:GetAttribute(`Item_{a}`)
		showToast(`+{b} {a}` .. (if typeof(total) == "number" then `  ({total})` else ""))
	elseif action == "Net" and a == 0 then
		showToast("Missed!")
	end
end)
