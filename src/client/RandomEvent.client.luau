--!strict
-- Random event display (RandomEventService). Client only shows things; the server decides when, what and the loot.
--
-- Visuals follow the Player attribute "ActiveEvent" (Fog / Storm / Tanker / nil): fog closes in, or the sky darkens
-- and it rains. Lighting changes made here are local to this player and are put back when the event ends.
-- Remotes.RandomEvent (server -> client): ("Warn", kind), ("Start", kind, seconds), ("Wave"), ("Crate", loot), ("End", kind).
-- Warnings are EdgeWarn cues at the screen edge, never text in the middle; only the crate's loot line is a toast.

local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))

local player = Players.LocalPlayer
local remote = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("RandomEvent") :: RemoteEvent

local EdgeWarn = require(script.Parent:WaitForChild("EdgeWarn"))

-- Each event's edge cue (brother A 2026-12-11: no text banners in the middle; show, don't tell). The fog and the storm
-- have no one place, so their cue sits at the top edge with a matching edge pulse; the tanker's cue points at it.
local LOOK: { [string]: { icon: string, color: Color3, sound: string? } } = {
	Fog = { icon = "🌫️", color = Color3.fromRGB(190, 200, 210) },
	Storm = { icon = "⛈️", color = Color3.fromRGB(40, 70, 170), sound = "Thunder" },
	Tanker = { icon = "🚢", color = Color3.fromRGB(255, 170, 60), sound = "ShipHorn" },
}

-- The tanker passing your raft (RandomEventService puts it in workspace.RandomEvents with RaftName).
local function tankerAt(): Vector3?
	local folder = workspace:FindFirstChild("RandomEvents")
	if not folder then
		return nil
	end
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	local best: Vector3? = nil
	local bestD = math.huge
	for _, m in folder:GetChildren() do
		if m:IsA("Model") and m.Name == "Tanker" then
			local p = m:GetPivot().Position
			local d = if root and root:IsA("BasePart") then (p - root.Position).Magnitude else 0
			if d < bestD then
				bestD = d
				best = p
			end
		end
	end
	return best
end

local function cue(kind: string, seconds: number, fresh: boolean)
	local look = LOOK[kind]
	if not look then
		return
	end
	EdgeWarn.Show("Event", {
		icon = look.icon,
		color = look.color,
		at = if kind == "Tanker" then tankerAt else nil,
		topIfLost = true,
		guide = kind == "Tanker",
		pulse = if fresh then look.color else nil,
		sound = if fresh then look.sound else nil,
		seconds = seconds,
	})
end

-- UI ---------------------------------------------------------------------

local gui = Instance.new("ScreenGui")
gui.Name = "RandomEvent"
gui.ResetOnSpawn = false
gui.DisplayOrder = 6
gui.Parent = player:WaitForChild("PlayerGui")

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
	-- crisp water drops and a foam ring (WaterFx), no soft mist
	pcall(function()
		local WaterFx = require(script.Parent:WaitForChild("WaterFx")) :: any
		WaterFx.Splash(Vector3.new(at.X, Config.RAFT_DECK_Y + Config.WATER_SURFACE_OFFSET, at.Z), 0.85) -- a storm wave: wet screen when close
	end)
	pcall(function()
		local Audio = require(script.Parent:WaitForChild("Audio")) :: any
		Audio.Play("Splash", at, 1.2)
	end)
end

-- Server messages --------------------------------------------------------

remote.OnClientEvent:Connect(function(action: any, a: any, _b: any)
	if action == "Warn" and typeof(a) == "string" then
		cue(a, Config.EVENT_WARNING_SECONDS, true)
	elseif action == "Start" and typeof(a) == "string" then
		cue(a, if a == "Tanker" then 20 else 7, false)
	elseif action == "Wave" then
		shake()
		if typeof(a) == "Vector3" then
			edgeSplash(a)
			-- a hammer cue on the spot the wave hit: fix it there
			local spot: Vector3 = a
			EdgeWarn.Show("EventFix", {
				guide = true,
				icon = "🔨",
				color = Color3.fromRGB(120, 200, 255),
				at = function(): Vector3?
					return spot
				end,
				near = 8,
				seconds = 5,
			})
		end
	elseif action == "Crate" and typeof(a) == "table" then
		local parts = {}
		for item, n in a do
			table.insert(parts, `+{n} {item}`)
		end
		table.sort(parts)
		showToast("Crate: " .. table.concat(parts, ", "))
	elseif action == "End" then
		EdgeWarn.Hide("Event")
	end
end)

player:GetAttributeChangedSignal("ActiveEvent"):Connect(applyVisuals)
applyVisuals()
