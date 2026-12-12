--!strict
-- Shooters (A-AI 2026-12-12, brother A: "Send all five"; Config.GUNS, GunService decides every shot).
-- With the Gun slot picked (Toolbar, HudBus "Tool" = "Gun", "Gun" = which one):
--   PC: click (hold = keep shooting) where the mouse points.
--   Phone: the big 💥 Shoot button (MobileHud "Shoot"); controller: R2 (MobileHud "Main" -> "Shoot").
--   Phone / controller aim: a ring soft-locks onto the nearest enemy in front within the gun's Range (or an open boss
--   weak spot); the shot goes there and you turn to face it. No ring: straight ahead (the middle of the screen).
-- Each shot here is only the look (arm-out pose, recoil, muzzle flash, sound, a pooled tracer); the server's own ray
-- says what was hit and the hit marker pops at that real point (HitMarkerService). No Scrap: a dry click and the Scrap
-- picture pops up (server "Empty").

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local CanAct = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("CanAct"))
local ItemInfo = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("ItemInfo"))
local Icons = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Icons"))
local HudBus = require(script.Parent:WaitForChild("HudBus"))
local Audio = require(script.Parent:WaitForChild("Audio"))
local ActionAnims = require(script.Parent:WaitForChild("ActionAnims"))

local G = Config.GUNS
local GUNS: { [string]: any } = {}
for _, g in G.List do
	GUNS[g.Name] = g
end

local player = Players.LocalPlayer
local remote = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("Gun") :: RemoteEvent

local function gunNow(): any
	if HudBus.GetState("Tool") ~= "Gun" then
		return nil
	end
	local name = HudBus.GetState("Gun")
	return if typeof(name) == "string" then GUNS[name] else nil
end

-- In your hand (the server shows it to everyone) + the arm-out pose -------------------------------------------------

local sentHold: string? = nil
local holdTrack: AnimationTrack? = nil
local function syncHold()
	local gun = gunNow()
	local name: string? = if gun and CanAct.Check(player) then gun.Name else nil
	if name ~= sentHold then
		sentHold = name
		remote:FireServer("Hold", name)
	end
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local animator = hum and hum:FindFirstChildOfClass("Animator")
	if name and animator and hum and hum.RigType == Enum.HumanoidRigType.R15 then
		if not holdTrack or (holdTrack :: any).Parent == nil then
			local anim = Instance.new("Animation")
			anim.AnimationId = G.HoldAnim
			local ok, track = pcall(function()
				return animator:LoadAnimation(anim)
			end)
			holdTrack = if ok then track else nil
			if holdTrack then
				holdTrack.Priority = Enum.AnimationPriority.Action
				holdTrack.Looped = true
			end
		end
		if holdTrack and not holdTrack.IsPlaying then
			holdTrack:Play(0.15)
		end
	elseif holdTrack and holdTrack.IsPlaying then
		holdTrack:Stop(0.15)
	end
end

-- Pooled looks (phones: nothing made per shot) ------------------------------------------------------------------------

local fxFolder = Instance.new("Folder")
fxFolder.Name = "GunFx"
fxFolder.Parent = workspace

local function fxPart(shape: Enum.PartType): Part
	local p = Instance.new("Part")
	p.Shape = shape
	p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery = true, false, false, false
	p.CastShadow = false
	p.Material = Enum.Material.Neon
	p.Transparency = 1
	p.Size = Vector3.new(0.3, 0.3, 0.3)
	p.Parent = fxFolder
	return p
end

type Flight = { part: Part, from: Vector3, to: Vector3, t0: number, len: number, gun: any, mine: boolean, what: string? }
local pool: { Part } = {}
for i = 1, G.ProjectilePool do
	pool[i] = fxPart(Enum.PartType.Block)
end
local nextPool = 1
local flights: { Flight } = {}

local puffs: { Part } = {}
for i = 1, 8 do
	puffs[i] = fxPart(Enum.PartType.Ball)
end
local nextPuff = 1

local flash = fxPart(Enum.PartType.Ball)
local flashLight = Instance.new("PointLight")
flashLight.Range = 10
flashLight.Brightness = 0
flashLight.Shadows = false
flashLight.Parent = flash

local function puff(at: Vector3, color: Color3, size: number)
	local p = puffs[nextPuff]
	nextPuff = nextPuff % #puffs + 1
	p.Color = color
	p.Size = Vector3.new(size * 0.3, size * 0.3, size * 0.3)
	p.Position = at
	p.Transparency = 0.2
	TweenService:Create(p, TweenInfo.new(0.25, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Size = Vector3.new(size, size, size),
		Transparency = 1,
	}):Play()
end

local function muzzleFlash(at: Vector3, color: Color3)
	flash.Color = color
	flash.Position = at
	flash.Size = Vector3.new(0.5, 0.5, 0.5)
	flash.Transparency = 0.1
	flashLight.Color = color
	flashLight.Brightness = 3
	TweenService:Create(flash, TweenInfo.new(0.09), { Size = Vector3.new(1.3, 1.3, 1.3), Transparency = 1 }):Play()
	TweenService:Create(flashLight, TweenInfo.new(0.12), { Brightness = 0 }):Play()
end

-- The tracer's shape by gun: a harpoon rod, a nail, a flare ball, a water blob, a pipe slug.
local function launch(gun: any, from: Vector3, to: Vector3, mine: boolean, what: string?)
	local p = pool[nextPool]
	nextPool = nextPool % #pool + 1
	local name = gun.Name
	p.Color = gun.Color
	p.Material = if name == "WaterCannon" then Enum.Material.Glass else Enum.Material.Neon
	p.Size = if name == "HarpoonGun" then Vector3.new(0.18, 0.18, 2.4)
		elseif name == "NailGun" then Vector3.new(0.1, 0.1, 0.7)
		elseif name == "FlareGun" then Vector3.new(0.7, 0.7, 0.7)
		elseif name == "WaterCannon" then Vector3.new(0.9, 0.9, 1.8)
		else Vector3.new(0.8, 0.8, 0.8)
	p.Transparency = if name == "WaterCannon" then 0.3 else 0
	local len = math.max(0.03, (to - from).Magnitude / gun.Speed)
	table.insert(flights, { part = p, from = from, to = to, t0 = os.clock(), len = len, gun = gun, mine = mine, what = what })
end

RunService.Heartbeat:Connect(function()
	local now = os.clock()
	for i = #flights, 1, -1 do
		local f = flights[i]
		local k = (now - f.t0) / f.len
		if k >= 1 then
			f.part.Transparency = 1
			table.remove(flights, i)
			local name = f.gun.Name
			local color = if name == "WaterCannon" then Color3.fromRGB(200, 240, 255) else f.gun.Color
			puff(f.to, color, if name == "PipeBlaster" then 4 elseif name == "WaterCannon" then 3.5 else 1.6)
		else
			local at = f.from:Lerp(f.to, k)
			if f.gun.Name == "FlareGun" then
				at += Vector3.new(0, math.sin(k * math.pi) * 2, 0) -- a little arc
			end
			f.part.CFrame = CFrame.lookAt(at, f.to)
		end
	end
end)

-- Aim: mouse on PC; a soft-lock ring on phones / controllers ---------------------------------------------------------

local FOLDERS = { "Mimics", "Mutants", "Iguanas", "Dogs", "NightHunters", "HoodBosses" }

local ring = Instance.new("BillboardGui")
ring.Name = "GunAimRing"
ring.Size = UDim2.fromScale(3.2, 3.2)
ring.AlwaysOnTop = true
ring.LightInfluence = 0
ring.Enabled = false
ring.Parent = player:WaitForChild("PlayerGui")
local ringFrame = Instance.new("Frame")
ringFrame.Size = UDim2.fromScale(1, 1)
ringFrame.BackgroundTransparency = 1
ringFrame.Parent = ring
do
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0.5, 0)
	c.Parent = ringFrame
	local s = Instance.new("UIStroke")
	s.Thickness = 4
	s.Color = Color3.fromRGB(255, 80, 60)
	s.Parent = ringFrame
	local dot = Instance.new("Frame")
	dot.AnchorPoint = Vector2.new(0.5, 0.5)
	dot.Position = UDim2.fromScale(0.5, 0.5)
	dot.Size = UDim2.fromScale(0.18, 0.18)
	dot.BackgroundColor3 = Color3.fromRGB(255, 80, 60)
	dot.Parent = ringFrame
	local dc = Instance.new("UICorner")
	dc.CornerRadius = UDim.new(0.5, 0)
	dc.Parent = dot
end

local function headPos(): Vector3?
	local char = player.Character
	local head = char and (char:FindFirstChild("Head") or char:FindFirstChild("HumanoidRootPart"))
	return if head and head:IsA("BasePart") then head.Position else nil
end

local function aimPartOf(inst: Instance): BasePart?
	if inst:IsA("BasePart") then
		return inst
	elseif inst:IsA("Model") then
		local m = inst :: Model
		return m.PrimaryPart or m:FindFirstChildWhichIsA("BasePart", true)
	end
	return nil
end

local function alive(inst: Instance): boolean
	local state = inst:GetAttribute("State")
	if state == "Under" or state == "Beaten" or state == "Flop" or state == "Flee" then
		return false
	end
	local hp = inst:GetAttribute("Health")
	return not (typeof(hp) == "number" and hp <= 0)
end

local lockPart: BasePart? = nil
local function findLock(gun: any): BasePart?
	local from = headPos()
	local cam = workspace.CurrentCamera
	if not from or not cam then
		return nil
	end
	local look = cam.CFrame.LookVector
	local best: BasePart? = nil
	local bestScore = math.huge
	local cosMax = math.cos(math.rad(G.AimLockAngle))
	local function try(p: BasePart?)
		if not p then
			return
		end
		local d = p.Position - from
		local dist = d.Magnitude
		if dist < 0.5 or dist > gun.Range then
			return
		end
		local dot = d.Unit:Dot(look)
		if dot < cosMax then
			return
		end
		local score = dist * (2 - dot)
		if score < bestScore then
			best, bestScore = p, score
		end
	end
	for _, name in FOLDERS do
		local folder = workspace:FindFirstChild(name)
		if folder then
			for _, e in folder:GetChildren() do
				if alive(e) and e:GetAttribute("Owner") == nil then
					try(aimPartOf(e))
				end
			end
		end
	end
	for _, p in CollectionService:GetTagged("BossWeakSpot") do
		if p:IsA("BasePart") and p:GetAttribute("Open") == true and p:GetAttribute("Broken") ~= true then
			try(p)
		end
	end
	return best
end

local lockClock = 0
RunService.RenderStepped:Connect(function(dt)
	local gun = gunNow()
	if not gun or not HudBus.AutoAim() then
		lockPart = nil
		ring.Enabled = false
		return
	end
	lockClock += dt
	if lockClock >= 0.1 then
		lockClock = 0
		lockPart = findLock(gun)
	end
	local p = lockPart
	if p and p.Parent then
		ring.Adornee = p
		ring.Enabled = true
	else
		ring.Enabled = false
	end
end)

local mouseParams = RaycastParams.new()
mouseParams.FilterType = Enum.RaycastFilterType.Exclude
mouseParams.IgnoreWater = false

-- Where this shot goes (a world point; the server only uses its direction).
local function aimPoint(gun: any): Vector3?
	local cam = workspace.CurrentCamera
	if not cam then
		return nil
	end
	if HudBus.AutoAim() then
		local p = lockPart
		if p and p.Parent then
			return p.Position
		end
	end
	local at = if HudBus.AutoAim() then cam.ViewportSize / 2 else UserInputService:GetMouseLocation()
	local ray = cam:ViewportPointToRay(at.X, at.Y)
	mouseParams.FilterDescendantsInstances = { player.Character :: Instance, fxFolder }
	local hit = workspace:Raycast(ray.Origin, ray.Direction * 600, mouseParams)
	return if hit then hit.Position else ray.Origin + ray.Direction * 600
end

-- The same kind of ray as the server's, only for where the tracer ends (the server's answer wins for hits).
local tracerParams = RaycastParams.new()
tracerParams.FilterType = Enum.RaycastFilterType.Exclude
tracerParams.IgnoreWater = true
local function tracerEnd(from: Vector3, aim: Vector3, range: number): Vector3
	local dir = aim - from
	if dir.Magnitude < 0.1 then
		return from
	end
	local to = from + dir.Unit * range
	local skip: { Instance } = { fxFolder }
	for _, p in Players:GetPlayers() do
		if p.Character then
			table.insert(skip, p.Character)
		end
	end
	tracerParams.FilterDescendantsInstances = skip
	local hit = workspace:Raycast(from, to - from, tracerParams)
	return if hit then hit.Position else to
end

-- No Scrap: the Scrap picture pops up in the middle of the screen with a red ✖ -----------------------------------------

local popGui = Instance.new("ScreenGui")
popGui.Name = "GunEmpty"
popGui.ResetOnSpawn = false
popGui.DisplayOrder = 6
popGui.Parent = player:WaitForChild("PlayerGui")
local pop = Instance.new("TextLabel")
pop.AnchorPoint = Vector2.new(0.5, 0.5)
pop.Position = UDim2.fromScale(0.5, 0.42)
pop.Size = UDim2.fromOffset(84, 84)
pop.BackgroundTransparency = 1
pop.TextScaled = true
pop.Font = Enum.Font.GothamBold
pop.Visible = false
pop.Parent = popGui
Icons.Put(pop, ItemInfo.Get("Scrap").Icon, 0)
local cross = Instance.new("TextLabel")
cross.AnchorPoint = Vector2.new(1, 1)
cross.Position = UDim2.fromScale(1.05, 1.05)
cross.Size = UDim2.fromScale(0.5, 0.5)
cross.BackgroundTransparency = 1
cross.TextScaled = true
cross.Font = Enum.Font.GothamBlack
cross.Text = "✖"
cross.TextColor3 = Color3.fromRGB(255, 60, 60)
cross.TextStrokeTransparency = 0
cross.ZIndex = 3
cross.Parent = pop
local popUntil = 0
local function showEmpty()
	Audio.Play(G.EmptySound)
	pop.Visible = true
	pop.Size = UDim2.fromOffset(60, 60)
	TweenService:Create(pop, TweenInfo.new(0.25, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Size = UDim2.fromOffset(84, 84) }):Play()
	popUntil = os.clock() + 1.2
	task.delay(1.25, function()
		if os.clock() >= popUntil then
			pop.Visible = false
		end
	end)
end

local outOfScrap = false -- the server said "Empty": click locally until Scrap comes in
local function scrapCount(): number
	local v = player:GetAttribute("Item_Scrap")
	return if typeof(v) == "number" then v else 0
end
player:GetAttributeChangedSignal("Item_Scrap"):Connect(function()
	if scrapCount() > 0 then
		outOfScrap = false
	end
end)

-- Shooting -------------------------------------------------------------------------------------------------------------

local triggerDown = false
local nextShot = 0

local function muzzlePos(): Vector3?
	local char = player.Character
	local held = char and char:FindFirstChild("HeldTool")
	local m = held and held:FindFirstChild("Muzzle")
	if m and m:IsA("Attachment") then
		return m.WorldPosition
	end
	return headPos()
end

local function shoot()
	local gun = gunNow()
	if not gun or not CanAct.Check(player) or player:GetAttribute("InCutscene") ~= nil then
		return
	end
	local now = os.clock()
	if now < nextShot then
		return
	end
	nextShot = now + gun.Cooldown
	if player:GetAttribute("Underwater") == true and not gun.Underwater then
		Audio.Play("Bubbles") -- only the harpoon works under water
		return
	end
	if outOfScrap and scrapCount() < 1 then
		showEmpty()
		return
	end
	local aim = aimPoint(gun)
	local from = headPos()
	if not aim or not from then
		return
	end
	-- phone / controller: turn to face what the ring is on
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	if HudBus.AutoAim() and root and root:IsA("BasePart") then
		local flat = Vector3.new(aim.X, root.Position.Y, aim.Z)
		if (flat - root.Position).Magnitude > 0.5 then
			root.CFrame = CFrame.lookAt(root.Position, flat)
		end
	end
	remote:FireServer("Shoot", gun.Name, aim)
	local muzzle = muzzlePos() or from
	muzzleFlash(muzzle, gun.Color)
	Audio.Play(gun.Sound, muzzle)
	ActionAnims.LeanBack((G.Recoil :: any)[gun.Name] or 4)
	ActionAnims.Kick(if gun.Name == "PipeBlaster" then 0.9 elseif gun.Name == "NailGun" then 0.15 else 0.35)
	launch(gun, muzzle, tracerEnd(from, aim, gun.Range), true, nil)
	player:SetAttribute("LastShot", now) -- for tests
end

RunService.Heartbeat:Connect(function()
	if triggerDown then
		if not gunNow() then
			triggerDown = false
		else
			shoot()
		end
	end
end)

UserInputService.InputBegan:Connect(function(input, processed)
	if processed or input.UserInputType ~= Enum.UserInputType.MouseButton1 then
		return
	end
	if gunNow() and not HudBus.IsTouch() then
		triggerDown = true
		shoot()
	end
end)
UserInputService.InputEnded:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.MouseButton1 then
		triggerDown = false
	end
end)

-- The phone's 💥 button and the controller's R2 (MobileHud "Main" -> "Shoot"): press = shoot, hold = keep shooting.
HudBus.RegisterAction("Shoot", function(down: boolean)
	triggerDown = down
	if down then
		shoot()
	end
end)

remote.OnClientEvent:Connect(function(kind: string, shooter: any, name: any, from: any, to: any, what: any)
	if kind == "Empty" then
		outOfScrap = true
		showEmpty()
	elseif kind == "Shot" and typeof(name) == "string" and typeof(from) == "Vector3" and typeof(to) == "Vector3" then
		local gun = GUNS[name]
		if not gun then
			return
		end
		if shooter ~= player then
			-- a crewmate's shot: their tracer and sound
			local cam = workspace.CurrentCamera
			if cam and (cam.CFrame.Position - from).Magnitude < 250 then
				launch(gun, from, to, false, what)
				Audio.Play(gun.Sound, from)
			end
		elseif what == "hit" then
			puff(to, Color3.fromRGB(255, 255, 255), 1.2) -- a white spark where the server says it landed
		end
	end
end)

HudBus.StateChanged:Connect(function(key: string)
	if key == "Tool" or key == "Gun" then
		syncHold()
	end
end)
player:GetAttributeChangedSignal("Downed"):Connect(syncHold)
player.CharacterAdded:Connect(function()
	sentHold = nil
	holdTrack = nil
	triggerDown = false
	task.defer(syncHold)
end)
