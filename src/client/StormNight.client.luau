--!strict
-- Storm night look (StormNightService, B-AI). Only shows things; the server decides when.
-- Player attribute "StormNight" = true -> rain around the camera + a dark blue-grey tint (put back after).
-- Remotes.StormNight (server -> client): ("Bolt", position) = a lightning strike on the sea + a white flash;
-- ("Rainbow", raftCore) = a rainbow over the sea for Config.STORM_NIGHT.RainbowSeconds.
-- The storm's edge warning (storm-cloud cue + dark-blue edge pulse) and wave splashes come from RandomEvent.client
-- (Remotes.RandomEvent "Storm").

local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local S = Config.STORM_NIGHT

local player = Players.LocalPlayer
local remote = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("StormNight") :: RemoteEvent

local rain: Part? = nil
local rainConn: RBXScriptConnection? = nil
local tint: ColorCorrectionEffect? = nil

local function stopStorm()
	if rainConn then
		rainConn:Disconnect()
		rainConn = nil
	end
	if rain then
		rain:Destroy()
		rain = nil
	end
	local t = tint
	if t then
		tint = nil
		local tw = TweenService:Create(t, TweenInfo.new(3), { Brightness = 0, Saturation = 0, Contrast = 0 })
		tw.Completed:Connect(function()
			t:Destroy()
		end)
		tw:Play()
	end
end

local function startStorm()
	if rain then
		return
	end
	local p = Instance.new("Part")
	p.Name = "StormNightRain"
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.Transparency = 1
	p.Size = Vector3.new(120, 1, 120)
	local e = Instance.new("ParticleEmitter")
	e.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	e.Color = ColorSequence.new(Color3.fromRGB(215, 230, 250))
	e.LightEmission = 0.2
	e.Size = NumberSequence.new(0.3)
	e.Squash = NumberSequence.new(-2.5) -- long thin streaks
	e.Transparency = NumberSequence.new(0.15)
	e.Lifetime = NumberRange.new(0.9, 1.2)
	e.Speed = NumberRange.new(75, 90)
	e.EmissionDirection = Enum.NormalId.Bottom
	e.Rate = 1000
	e.Parent = p
	p.Parent = workspace
	rain = p
	rainConn = RunService.RenderStepped:Connect(function()
		local camera = workspace.CurrentCamera
		if camera and rain then
			rain.CFrame = CFrame.new(camera.CFrame.Position + Vector3.new(0, 45, 0))
		end
	end)
	local cc = Instance.new("ColorCorrectionEffect")
	cc.Name = "StormNightTint"
	cc.Parent = Lighting
	tint = cc
	TweenService:Create(cc, TweenInfo.new(3), {
		Brightness = -0.2,
		Saturation = -0.55,
		Contrast = 0.15,
		TintColor = Color3.fromRGB(185, 200, 225),
	}):Play()
end

local function apply()
	if player:GetAttribute("StormNight") == true then
		startStorm()
	else
		stopStorm()
	end
end

-- A jagged neon bolt from the sky to the sea, a flash, then it fades.
local function bolt(at: Vector3)
	local model = Instance.new("Model")
	model.Name = "StormBolt"
	local top = at + Vector3.new(math.random(-20, 20), 180, math.random(-20, 20))
	local prev = top
	local steps = 7
	for i = 1, steps do
		local t = i / steps
		local nextPoint = top:Lerp(at, t)
		if i < steps then
			nextPoint += Vector3.new(math.random(-9, 9), 0, math.random(-9, 9))
		end
		local seg = Instance.new("Part")
		seg.Anchored = true
		seg.CanCollide = false
		seg.CanQuery = false
		seg.CanTouch = false
		seg.Material = Enum.Material.Neon
		seg.Color = Color3.fromRGB(215, 230, 255)
		local len = (nextPoint - prev).Magnitude
		seg.Size = Vector3.new(0.8, 0.8, len)
		seg.CFrame = CFrame.lookAt((prev + nextPoint) / 2, nextPoint)
		seg.Parent = model
		prev = nextPoint
	end
	local light = Instance.new("PointLight")
	light.Range = 60
	light.Brightness = 6
	light.Color = Color3.fromRGB(215, 230, 255)
	light.Parent = model:FindFirstChildWhichIsA("BasePart")
	model.Parent = workspace
	local flash = Instance.new("ColorCorrectionEffect")
	flash.Name = "StormFlash"
	flash.Brightness = 0.35
	flash.Parent = Lighting
	TweenService:Create(flash, TweenInfo.new(0.35), { Brightness = 0 }):Play()
	task.delay(0.12, function()
		for _, part in model:GetChildren() do
			if part:IsA("BasePart") then
				TweenService:Create(part, TweenInfo.new(0.3), { Transparency = 1 }):Play()
			end
		end
	end)
	task.delay(0.5, function()
		model:Destroy()
		flash:Destroy()
	end)
	pcall(function()
		local Audio = require(script.Parent:WaitForChild("Audio")) :: any
		Audio.Play("Bolt", at) -- the crack, then the rumble rolling in (Pro Sound Effects)
		task.delay(0.6, function()
			Audio.Play("Thunder")
		end)
	end)
end

-- Seven glowing bands in a half circle over the sea, away from the camera's side of the raft.
local function rainbow(core: Vector3)
	local camera = workspace.CurrentCamera
	local look = if camera then camera.CFrame.LookVector else Vector3.new(0, 0, -1)
	local dir = Vector3.new(look.X, 0, look.Z)
	dir = if dir.Magnitude > 1e-3 then dir.Unit else Vector3.new(0, 0, -1)
	local centre = core + dir * 320 + Vector3.new(0, -10, 0)
	local side = Vector3.new(-dir.Z, 0, dir.X)
	local colours = {
		Color3.fromRGB(255, 70, 70), Color3.fromRGB(255, 150, 50), Color3.fromRGB(255, 230, 80),
		Color3.fromRGB(90, 220, 110), Color3.fromRGB(80, 170, 255), Color3.fromRGB(90, 100, 230),
		Color3.fromRGB(170, 90, 230),
	}
	local model = Instance.new("Model")
	model.Name = "StormRainbow"
	local segments = 24
	local parts = {}
	for band, colour in colours do
		local radius = 150 - (band - 1) * 6
		for i = 0, segments - 1 do
			local a0 = math.pi * i / segments
			local a1 = math.pi * (i + 1) / segments
			local p0 = centre + side * math.cos(a0) * radius + Vector3.new(0, math.sin(a0) * radius, 0)
			local p1 = centre + side * math.cos(a1) * radius + Vector3.new(0, math.sin(a1) * radius, 0)
			local seg = Instance.new("Part")
			seg.Anchored = true
			seg.CanCollide = false
			seg.CanQuery = false
			seg.CanTouch = false
			seg.CastShadow = false
			seg.Material = Enum.Material.Neon
			seg.Color = colour
			seg.Transparency = 1
			seg.Size = Vector3.new(6, 0.5, (p1 - p0).Magnitude + 0.6)
			seg.CFrame = CFrame.lookAt((p0 + p1) / 2, p1)
			seg.Parent = model
			table.insert(parts, seg)
		end
	end
	model.Parent = workspace
	for _, seg in parts do
		TweenService:Create(seg, TweenInfo.new(4), { Transparency = 0.55 }):Play()
	end
	task.delay(math.max(5, S.RainbowSeconds - 5), function()
		for _, seg in parts do
			TweenService:Create(seg, TweenInfo.new(5), { Transparency = 1 }):Play()
		end
		task.delay(5.5, function()
			model:Destroy()
		end)
	end)
end

remote.OnClientEvent:Connect(function(action: any, a: any)
	if action == "Bolt" and typeof(a) == "Vector3" then
		bolt(a)
	elseif action == "Rainbow" and typeof(a) == "Vector3" then
		rainbow(a)
	end
end)

player:GetAttributeChangedSignal("StormNight"):Connect(apply)
apply()
