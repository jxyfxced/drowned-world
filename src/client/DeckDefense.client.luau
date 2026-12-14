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
local splashes: { Part } = {}
for i = 1, JETS do
	jets[i] = fxPart(Enum.PartType.Cylinder, D.Pump.Color, Enum.Material.Glass)
	splashes[i] = fxPart(Enum.PartType.Ball, Color3.fromRGB(220, 245, 255), Enum.Material.Glass)
end
local nextFx = 1
local streak = fxPart(Enum.PartType.Block, Color3.fromRGB(255, 80, 50), Enum.Material.Neon)

local function near(at: Vector3): boolean
	local cam = workspace.CurrentCamera
	return cam ~= nil and (cam.CFrame.Position - at).Magnitude < 300
end

local function spray(from: Vector3, to: Vector3)
	local i = nextFx
	nextFx = nextFx % JETS + 1
	local jet, splash = jets[i], splashes[i]
	local len = (to - from).Magnitude
	-- the jet: a thick water rope that thins out and fades
	jet.Size = Vector3.new(len, 0.7, 0.7)
	jet.CFrame = CFrame.lookAt(from:Lerp(to, 0.5), to) * CFrame.Angles(0, math.pi / 2, 0)
	jet.Transparency = 0.25
	TweenService:Create(jet, TweenInfo.new(0.45, Enum.EasingStyle.Quad), { Transparency = 1, Size = Vector3.new(len, 0.25, 0.25) }):Play()
	splash.Position = to
	splash.Size = Vector3.new(1, 1, 1)
	splash.Transparency = 0.2
	TweenService:Create(splash, TweenInfo.new(0.35, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Size = Vector3.new(4.5, 4.5, 4.5),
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
