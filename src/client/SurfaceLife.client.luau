--!strict
-- Life on the water round you (brother A 2026-12-10: "more things spawn in water near rafts"). Looks only, on this
-- client (Config.SURFACE_LIFE). While you are out at sea (not on the Dock):
--   * every few seconds a little fish jumps out of the water near you with a splash ring (at night they glow),
--   * by day now and then two dolphins leap past the raft,
--   * now and then a sea turtle paddles by on the surface.
-- Things to catch (debris, sea-floor loot) still come from the server (DebrisService, SeaLootService).

local AssetService = game:GetService("AssetService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local Audio = require(script.Parent:WaitForChild("Audio"))
local WaterFx = require(script.Parent:WaitForChild("WaterFx"))

local L = Config.SURFACE_LIFE
local player = Players.LocalPlayer
local rng = Random.new()
local SEA_Y = Config.RAFT_DECK_Y + Config.WATER_SURFACE_OFFSET

local folder = Instance.new("Folder")
folder.Name = "SurfaceLife"
folder.Parent = workspace

local templates: { [string]: BasePart } = {}
for name, look in { Fish = L.Fish, Dolphin = L.Dolphin, Turtle = L.Turtle } do
	task.spawn(function()
		if look.Mesh == "" then
			return
		end
		local ok, mesh = pcall(function()
			return AssetService:CreateMeshPartAsync(Content.fromUri(look.Mesh), { CollisionFidelity = Enum.CollisionFidelity.Box })
		end)
		if ok and mesh then
			mesh.TextureID = look.Texture
			mesh.Size = look.Size
			mesh.Anchored, mesh.CanCollide, mesh.CanQuery, mesh.CanTouch = true, false, false, false
			templates[name] = mesh
		end
	end)
end

local function make(name: string, color: Color3): BasePart
	local t = templates[name]
	local p: BasePart
	if t then
		p = t:Clone()
	else
		local part = Instance.new("Part")
		part.Shape = Enum.PartType.Ball
		part.Size = (L :: any)[name].Size
		part.Color = color
		part.Anchored, part.CanCollide, part.CanQuery, part.CanTouch = true, false, false, false
		p = part
	end
	p.CastShadow = false
	p.Parent = folder
	return p
end

local function night(): boolean
	return workspace:GetAttribute("IsNight") == true
end

-- A white ring that grows and fades on the water.
local function splash(at: Vector3, size: number, sound: boolean)
	local ring = Instance.new("Part")
	ring.Shape = Enum.PartType.Cylinder
	ring.Size = Vector3.new(0.15, size, size)
	ring.CFrame = CFrame.new(at.X, SEA_Y + 0.1, at.Z) * CFrame.Angles(0, 0, math.rad(90))
	ring.Anchored, ring.CanCollide, ring.CanQuery, ring.CanTouch, ring.CastShadow = true, false, false, false, false
	ring.Material = Enum.Material.Neon
	ring.Color = Color3.fromRGB(235, 250, 255)
	ring.Transparency = 0.25
	ring.Parent = folder
	WaterFx.Splash(Vector3.new(at.X, SEA_Y, at.Z), 0.12)
	TweenService:Create(ring, TweenInfo.new(0.7, Enum.EasingStyle.Quad), { Size = Vector3.new(0.15, size * 3, size * 3), Transparency = 1 }):Play()
	task.delay(0.75, function()
		ring:Destroy()
	end)
	if sound then
		Audio.Play("Splash", at, 1.25)
	end
end

-- Where am I? nil when not at sea (on the Dock, dead, or high up a building).
local function centre(): Vector3?
	if player:GetAttribute("InLobby") == true then
		return nil
	end
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root or math.abs(root.Position.Y - SEA_Y) > L.MaxHeight then
		return nil
	end
	return root.Position
end

local function spotNear(c: Vector3, minR: number, maxR: number): Vector3
	local a = rng:NextNumber(0, math.pi * 2)
	local r = rng:NextNumber(minR, maxR)
	return Vector3.new(c.X + math.cos(a) * r, SEA_Y, c.Z + math.sin(a) * r)
end

-- Moves a part along an arc out of the water and back in (a jump), facing where it goes.
local function leap(p: BasePart, from: Vector3, to: Vector3, height: number, seconds: number, ring: number, sound: boolean)
	splash(from, ring, sound)
	local t0 = os.clock()
	local dir = (to - from)
	local conn
	conn = RunService.RenderStepped:Connect(function()
		local k = (os.clock() - t0) / seconds
		if k >= 1 or not p.Parent then
			conn:Disconnect()
			if p.Parent then
				splash(to, ring, false)
			end
			return
		end
		local pos = from + dir * k + Vector3.new(0, math.sin(k * math.pi) * height, 0)
		local slope = math.cos(k * math.pi) * height * math.pi / math.max(dir.Magnitude, 0.1)
		local flat = Vector3.new(dir.X, 0, dir.Z).Unit
		p.CFrame = CFrame.lookAt(pos, pos + flat + Vector3.new(0, slope, 0))
	end)
	task.wait(seconds)
end

local function fishJump(c: Vector3)
	local glow = night()
	local p = make("Fish", Color3.fromRGB(150, 200, 230))
	if glow then
		p.Material = Enum.Material.Neon
		p.Color = Color3.fromRGB(110, 255, 230)
		if p:IsA("MeshPart") then
			p.TextureID = ""
		end
	end
	local from = spotNear(c, L.Near[1], L.Near[2])
	local a = rng:NextNumber(0, math.pi * 2)
	local len = rng:NextNumber(4, 8)
	local to = from + Vector3.new(math.cos(a) * len, 0, math.sin(a) * len)
	leap(p, from, to, rng:NextNumber(2, 3.5), rng:NextNumber(0.7, 1), 1.2, false)
	p:Destroy()
end

local function dolphins(c: Vector3)
	local a = rng:NextNumber(0, math.pi * 2)
	local side = Vector3.new(math.cos(a), 0, math.sin(a))
	local along = Vector3.new(-side.Z, 0, side.X)
	local dist = rng:NextNumber(L.DolphinDist[1], L.DolphinDist[2])
	local J = L.DolphinLeap
	local start = Vector3.new(c.X, SEA_Y, c.Z) + side * dist - along * (J.Length * 2)
	for i = 0, 1 do
		task.spawn(function()
			task.wait(i * 0.45)
			local p = make("Dolphin", Color3.fromRGB(120, 150, 180))
			p.Size *= L.DolphinScale
			local pos = start + side * (i * 6)
			for _ = 1, 4 do
				local nextPos = pos + along * J.Length
				leap(p, pos, nextPos, J.Height, J.Seconds, 3.6, i == 0)
				-- a short swim under the surface before the next leap
				p.CFrame = CFrame.lookAt(nextPos - Vector3.new(0, 2, 0), nextPos - Vector3.new(0, 2, 0) + along)
				task.wait(0.35)
				pos = nextPos
			end
			p:Destroy()
		end)
	end
end

local function turtle(c: Vector3)
	local p = make("Turtle", Color3.fromRGB(80, 160, 90))
	local a = rng:NextNumber(0, math.pi * 2)
	local side = Vector3.new(math.cos(a), 0, math.sin(a))
	local along = Vector3.new(-side.Z, 0, side.X)
	local dist = rng:NextNumber(L.Near[1], L.Near[2] * 0.8)
	local from = Vector3.new(c.X, SEA_Y - 0.25, c.Z) + side * dist - along * 45
	local seconds = 90 / L.TurtleSpeed
	local t0 = os.clock()
	local conn
	conn = RunService.RenderStepped:Connect(function()
		local k = (os.clock() - t0) / seconds
		if k >= 1 or not p.Parent then
			conn:Disconnect()
			p:Destroy()
			return
		end
		local t = os.clock() - t0
		local pos = from + along * (90 * k) + Vector3.new(0, math.sin(t * 2) * 0.12, 0)
		p.CFrame = CFrame.lookAt(pos, pos + along) * CFrame.Angles(0, 0, math.sin(t * 2.4) * math.rad(6))
	end)
end

local function loop(every: { number }, fn: (Vector3) -> (), dayOnly: boolean)
	task.spawn(function()
		task.wait(rng:NextNumber(every[1], every[2]) * 0.5)
		while true do
			local c = centre()
			if c and not (dayOnly and night()) then
				task.spawn(fn, c)
			end
			task.wait(rng:NextNumber(every[1], every[2]))
		end
	end)
end

if L.Enabled then
	loop(L.FishEvery, fishJump, false)
	loop(L.DolphinEvery, dolphins, true)
	loop(L.TurtleEvery, turtle, true)
end
