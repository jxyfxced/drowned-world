--!strict
-- Random event display (RandomEventService). Client only shows things; the server decides when, what and the loot.
--
-- Visuals follow the Player attribute "ActiveEvent" (Fog / Storm / Tanker / nil): fog closes in, or the sky darkens
-- and it rains. Lighting changes made here are local to this player and are put back when the event ends.
-- Remotes.RandomEvent (server -> client): ("Warn", kind), ("Start", kind, seconds), ("Wave"), ("Crate", loot), ("End", kind).

local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))

local player = Players.LocalPlayer
local remote = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("RandomEvent") :: RemoteEvent

local TEXT: { [string]: { warn: string, title: string, line: string, finish: string } } = {
	Fog = {
		warn = "A grey wall is rolling over the water…",
		title = "FOG OF MIMICS",
		line = "Something moves in the fog. Keep your raft close. (V hits)",
		finish = "The fog lifts.",
	},
	Storm = {
		warn = "The sky turns black. A storm is coming!",
		title = "STORM",
		line = "Waves will break your raft. Repair pieces as they crack.",
		finish = "The storm passes. Debris washes up around you.",
	},
	Tanker = {
		warn = "A ship's horn, somewhere close…",
		title = "DRIFTING TANKER",
		line = "Crates are sliding off its deck. Hook them (F)!",
		finish = "The tanker drifts out of sight.",
	},
}

-- UI ---------------------------------------------------------------------

local gui = Instance.new("ScreenGui")
gui.Name = "RandomEvent"
gui.ResetOnSpawn = false
gui.DisplayOrder = 6
gui.Parent = player:WaitForChild("PlayerGui")

local banner = Instance.new("Frame")
banner.Name = "Banner"
banner.AnchorPoint = Vector2.new(0.5, 0)
banner.Position = UDim2.new(0.5, 0, 0.22, 0)
banner.Size = UDim2.fromOffset(460, 78)
banner.BackgroundColor3 = Color3.fromRGB(22, 22, 28)
banner.BackgroundTransparency = 0.2
banner.Visible = false
banner.Parent = gui
local corner = Instance.new("UICorner")
corner.CornerRadius = UDim.new(0, 10)
corner.Parent = banner
local stroke = Instance.new("UIStroke")
stroke.Color = Color3.fromRGB(255, 170, 60)
stroke.Thickness = 2
stroke.Parent = banner

local function label(name: string, font: Enum.Font, size: number, y: number, h: number): TextLabel
	local l = Instance.new("TextLabel")
	l.Name = name
	l.BackgroundTransparency = 1
	l.Position = UDim2.fromOffset(12, y)
	l.Size = UDim2.new(1, -24, 0, h)
	l.Font = font
	l.TextSize = size
	l.TextColor3 = Color3.new(1, 1, 1)
	l.TextWrapped = true
	l.Parent = banner
	return l
end
local titleLabel = label("Title", Enum.Font.GothamBlack, 24, 8, 30)
titleLabel.TextColor3 = Color3.fromRGB(255, 190, 90)
local lineLabel = label("Line", Enum.Font.Gotham, 16, 40, 32)

local toast = Instance.new("TextLabel")
toast.Name = "Toast"
toast.AnchorPoint = Vector2.new(0.5, 0)
toast.Position = UDim2.new(0.5, 0, 0.22, 86)
toast.Size = UDim2.fromOffset(420, 28)
toast.BackgroundColor3 = Color3.fromRGB(22, 22, 28)
toast.BackgroundTransparency = 0.35
toast.Font = Enum.Font.GothamBold
toast.TextSize = 16
toast.TextColor3 = Color3.new(1, 1, 1)
toast.Visible = false
toast.Parent = gui

local bannerToken = 0
local function showBanner(title: string, line: string, seconds: number)
	bannerToken += 1
	local token = bannerToken
	titleLabel.Text = title
	lineLabel.Text = line
	banner.Visible = true
	task.delay(seconds, function()
		if token == bannerToken then
			banner.Visible = false
		end
	end)
end

local toastToken = 0
local function showToast(text: string)
	toastToken += 1
	local token = toastToken
	toast.Text = text
	toast.Visible = true
	task.delay(3, function()
		if token == toastToken then
			toast.Visible = false
		end
	end)
end

-- Visuals ----------------------------------------------------------------

local saved: { [string]: any }? = nil
local tweens: { Tween } = {}
local rain: Part? = nil
local rainConn: RBXScriptConnection? = nil
local tint: ColorCorrectionEffect? = nil

local function tween(object: Instance, goal: { [string]: any })
	local t = TweenService:Create(object, TweenInfo.new(4), goal)
	table.insert(tweens, t)
	t:Play()
end

local function clearVisuals()
	for _, t in tweens do
		t:Cancel()
	end
	tweens = {}
	if rainConn then
		rainConn:Disconnect()
		rainConn = nil
	end
	if rain then
		rain:Destroy()
		rain = nil
	end
	if tint then
		local t = tint
		tint = nil
		TweenService:Create(t, TweenInfo.new(3), { Brightness = 0, Saturation = 0, Contrast = 0 }):Play()
		task.delay(3.1, function()
			t:Destroy()
		end)
	end
	local s = saved
	if s then
		saved = nil
		local atmosphere = Lighting:FindFirstChildOfClass("Atmosphere")
		if atmosphere and s.Density ~= nil then
			TweenService:Create(atmosphere, TweenInfo.new(4), { Density = s.Density, Haze = s.Haze }):Play()
		end
		TweenService:Create(Lighting, TweenInfo.new(4), { FogEnd = s.FogEnd, FogStart = s.FogStart }):Play()
		Lighting.FogColor = s.FogColor
	end
end

local function saveLighting()
	if saved then
		return
	end
	local atmosphere = Lighting:FindFirstChildOfClass("Atmosphere")
	saved = {
		FogEnd = Lighting.FogEnd,
		FogStart = Lighting.FogStart,
		FogColor = Lighting.FogColor,
		Density = atmosphere and atmosphere.Density,
		Haze = atmosphere and atmosphere.Haze,
	}
end

local function fogIn(distance: number, color: Color3)
	saveLighting()
	Lighting.FogColor = color
	-- With an Atmosphere in Lighting, FogEnd does nothing; thicken the atmosphere instead.
	local atmosphere = Lighting:FindFirstChildOfClass("Atmosphere")
	if atmosphere then
		tween(atmosphere, { Density = 0.75, Haze = 3 })
	end
	tween(Lighting, { FogStart = 0, FogEnd = distance })
end

local function startRain()
	local part = Instance.new("Part")
	part.Name = "EventRain"
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.Transparency = 1
	part.Size = Vector3.new(80, 1, 80)
	local emitter = Instance.new("ParticleEmitter")
	emitter.Texture = "rbxasset://textures/particles/sparkles_main.dds" -- TODO(brother): real rain streak texture (art-needed.md)
	emitter.Color = ColorSequence.new(Color3.fromRGB(180, 200, 220))
	emitter.Size = NumberSequence.new(0.15)
	emitter.Transparency = NumberSequence.new(0.3)
	emitter.Rate = 400
	emitter.Lifetime = NumberRange.new(1, 1.4)
	emitter.Speed = NumberRange.new(60, 70)
	emitter.EmissionDirection = Enum.NormalId.Bottom
	emitter.Parent = part
	part.Parent = workspace
	rain = part
	rainConn = RunService.RenderStepped:Connect(function()
		local camera = workspace.CurrentCamera
		if camera and rain then
			rain.CFrame = CFrame.new(camera.CFrame.Position + Vector3.new(0, 30, 0))
		end
	end)
	local cc = Instance.new("ColorCorrectionEffect")
	cc.Name = "EventStormTint"
	cc.Parent = Lighting
	tint = cc
	tween(cc, { Brightness = -0.15, Saturation = -0.45, Contrast = 0.1 })
end

local current: string? = nil
local function applyVisuals()
	local kind = player:GetAttribute("ActiveEvent")
	if kind == current then
		return
	end
	clearVisuals()
	current = if typeof(kind) == "string" then kind else nil
	if current == "Fog" then
		fogIn(Config.EVENT_FOG_DISTANCE, Color3.fromRGB(185, 190, 195))
	elseif current == "Storm" then
		fogIn(Config.EVENT_FOG_DISTANCE * 4, Color3.fromRGB(60, 65, 75))
		startRain()
	end
end

local function shake()
	local camera = workspace.CurrentCamera
	if not camera then
		return
	end
	local start = os.clock()
	local conn: RBXScriptConnection
	conn = RunService.RenderStepped:Connect(function()
		local t = os.clock() - start
		if t > 0.5 then
			conn:Disconnect()
			return
		end
		local power = (0.5 - t) * 0.6
		camera.CFrame *= CFrame.Angles(math.rad((math.random() - 0.5) * power * 6), 0, math.rad((math.random() - 0.5) * power * 6))
	end)
end

-- A white burst of spray on the raft's edge where a storm wave hits (no water on the deck itself).
local function edgeSplash(at: Vector3)
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.Transparency = 1
	p.Size = Vector3.new(6, 1, 6)
	p.Position = Vector3.new(at.X, Config.RAFT_DECK_Y, at.Z)
	p.Parent = workspace
	local e = Instance.new("ParticleEmitter")
	e.Texture = "rbxasset://textures/particles/smoke_main.dds"
	e.Color = ColorSequence.new(Color3.fromRGB(235, 248, 255))
	e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1.5), NumberSequenceKeypoint.new(1, 4.5) })
	e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.05), NumberSequenceKeypoint.new(1, 1) })
	e.Lifetime = NumberRange.new(0.6, 1.1)
	e.Speed = NumberRange.new(16, 26)
	e.SpreadAngle = Vector2.new(35, 35)
	e.Acceleration = Vector3.new(0, -45, 0)
	e.EmissionDirection = Enum.NormalId.Top
	e.Rate = 0
	e.Parent = p
	e:Emit(70)
	pcall(function()
		local WaterFx = require(script.Parent:WaitForChild("WaterFx")) :: any
		WaterFx.Splash(Vector3.new(at.X, Config.RAFT_DECK_Y, at.Z), 0.85) -- a storm wave: wet screen when close
	end)
	pcall(function()
		local Audio = require(script.Parent:WaitForChild("Audio")) :: any
		Audio.Play("Splash", at, 1.2)
	end)
	task.delay(2, function()
		p:Destroy()
	end)
end

-- Server messages --------------------------------------------------------

remote.OnClientEvent:Connect(function(action: any, a: any, _b: any)
	if action == "Warn" and TEXT[a] then
		showBanner("⚠  " .. TEXT[a].title, TEXT[a].warn, Config.EVENT_WARNING_SECONDS)
	elseif action == "Start" and TEXT[a] then
		showBanner(TEXT[a].title, TEXT[a].line, 7)
	elseif action == "Wave" then
		shake()
		if typeof(a) == "Vector3" then
			edgeSplash(a)
		end
		showToast("🌊 Splash! Fix the edge")
	elseif action == "Crate" and typeof(a) == "table" then
		local parts = {}
		for item, n in a do
			table.insert(parts, `+{n} {item}`)
		end
		table.sort(parts)
		showToast("Crate: " .. table.concat(parts, ", "))
	elseif action == "End" and TEXT[a] then
		showBanner(TEXT[a].title, TEXT[a].finish, 5)
	end
end)

player:GetAttributeChangedSignal("ActiveEvent"):Connect(applyVisuals)
applyVisuals()
