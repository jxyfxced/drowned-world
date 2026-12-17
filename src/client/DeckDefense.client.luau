--!strict
-- Raft defenses, the look of a use (a/city-defense, A-AI 2026-12-14; DeckDefenseService, Config.DECK_DEFENSE):
--   "Spray": a water jet from the pump's brass nozzle to where the server aimed, a splash where it lands.
--   "Flare": a red streak from the mortar tube up to the flare (the server makes the flare itself).
-- Look only, cheap for phones: a few reused parts, nothing decides anything here.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local Audio = require(script.Parent:WaitForChild("Audio"))

local D = Config.DECK_DEFENSE
local remote = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("DeckDefense") :: RemoteEvent
local _player = Players.LocalPlayer

local folder = Instance.new("Folder")
folder.Name = "DeckDefenseFx"
folder.Parent = workspace

local function fxPart(shape: Enum.PartType, color: Color3, mat: Enum.Material): Part
	local p = Instance.new("Part")
	p.Shape = shape
	p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery = true, false, false, false
	p.CastShadow = false
	p.Color = color
	p.Material = mat
	p.Transparency = 1
	p.Size = Vector3.new(0.2, 0.2, 0.2)
	p.Parent = folder
	return p
end

local JETS = 4
local jets: { Part } = {}
local cores: { Part } = {}
local splashes: { Part } = {}
local mists: { Part } = {}
for i = 1, JETS do
	jets[i] = fxPart(Enum.PartType.Cylinder, D.Pump.Color, Enum.Material.Glass)
	cores[i] = fxPart(Enum.PartType.Cylinder, Color3.fromRGB(235, 250, 255), Enum.Material.Neon)
	splashes[i] = fxPart(Enum.PartType.Ball, Color3.fromRGB(220, 245, 255), Enum.Material.Glass)
	mists[i] = fxPart(Enum.PartType.Ball, Color3.fromRGB(240, 252, 255), Enum.Material.SmoothPlastic)
end
local nextFx = 1
local streak = fxPart(Enum.PartType.Block, Color3.fromRGB(255, 80, 50), Enum.Material.Neon)

local function near(at: Vector3): boolean
	local cam = workspace.CurrentCamera
	return cam ~= nil and (cam.CFrame.Position - at).Magnitude < 300
end

local function spray(from: Vector3, to: Vector3)
	if (to - from).Magnitude < 0.1 then
		return
	end
	local i = nextFx
	nextFx = nextFx % JETS + 1
	local jet, core, splash, mist = jets[i], cores[i], splashes[i], mists[i]
	local len = (to - from).Magnitude
	local jetCF = CFrame.lookAt(from:Lerp(to, 0.5), to) * CFrame.Angles(0, math.pi / 2, 0)
	-- outer pressurized water stream + crisp white-foam core
	jet.Size = Vector3.new(len, 0.9, 0.9)
	jet.CFrame = jetCF
	jet.Transparency = 0.2
	TweenService:Create(jet, TweenInfo.new(0.45, Enum.EasingStyle.Quad), { Transparency = 1, Size = Vector3.new(len, 0.28, 0.28) }):Play()
	core.Size = Vector3.new(len, 0.32, 0.32)
	core.CFrame = jetCF
	core.Transparency = 0.3
	TweenService:Create(core, TweenInfo.new(0.32, Enum.EasingStyle.Quad), { Transparency = 1, Size = Vector3.new(len, 0.08, 0.08) }):Play()
	-- impact splash + foam mist burst
	splash.Position = to
	splash.Size = Vector3.new(1.2, 1.2, 1.2)
	splash.Transparency = 0.18
	TweenService:Create(splash, TweenInfo.new(0.38, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Size = Vector3.new(5.4, 5.4, 5.4),
		Transparency = 1,
	}):Play()
	mist.Position = to + Vector3.new(0, 0.6, 0)
	mist.Size = Vector3.new(1.6, 1.6, 1.6)
	mist.Transparency = 0.45
	TweenService:Create(mist, TweenInfo.new(0.42, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Size = Vector3.new(6.8, 4.2, 6.8),
		Transparency = 1,
	}):Play()
	Audio.Play(D.Pump.Sound, from)
end

local function flare(from: Vector3, at: Vector3)
	local len = (at - from).Magnitude
	streak.Size = Vector3.new(0.4, 0.4, len)
	streak.CFrame = CFrame.lookAt(from:Lerp(at, 0.5), at)
	streak.Transparency = 0.1
	TweenService:Create(streak, TweenInfo.new(0.8), { Transparency = 1 }):Play()
	Audio.Play(D.Flare.Sound, from)
end

remote.OnClientEvent:Connect(function(kind: any, a: any, b: any)
	if kind == "Spray" and typeof(a) == "Vector3" and typeof(b) == "Vector3" and near(a) then
		spray(a, b)
	elseif kind == "Flare" and typeof(a) == "Vector3" and typeof(b) == "Vector3" and near(a) then
		flare(a, b)
	end
end)
