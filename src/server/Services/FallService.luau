--!strict
-- Fall damage (boss 2026-12-14: the hard-fall ragdoll is gone, "players just take fall damage"). Config.FALL_DAMAGE.
-- The server watches every player's body speed: while falling it keeps the fastest downward speed; when the fall stops
-- on a floor (a short ray down hits something solid that is not water) it hurts by how far that speed was over Safe.
-- Never in water, seated, in a cutscene, while down, or right after a safety put-back / teleport (speed zeroed in
-- mid-air: no floor under you, so no landing).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config")) :: any
local GearService = require(script.Parent:WaitForChild("GearService")) :: any

local F = Config.FALL_DAMAGE
local FallService = {}

local peak: { [Player]: number } = {}

local params = RaycastParams.new()
params.FilterType = Enum.RaycastFilterType.Exclude
params.IgnoreWater = false
params.RespectCanCollide = true

local function landed(player: Player, hum: Humanoid, root: BasePart, speed: number)
	if player:GetAttribute("InCutscene") == true or player:GetAttribute("Downed") ~= nil then
		return
	end
	local putBack = player:GetAttribute("PutBackAt")
	if typeof(putBack) == "number" and Workspace:GetServerTimeNow() - putBack < 1.5 then
		return
	end
	if hum.SeatPart ~= nil or hum:GetState() == Enum.HumanoidStateType.Swimming then
		return
	end
	params.FilterDescendantsInstances = { player.Character :: Model }
	local hit = Workspace:Raycast(root.Position, Vector3.new(0, -F.Floor, 0), params)
	if not hit or hit.Material == Enum.Material.Water then
		return -- a splash, or stopped in mid-air (a teleport)
	end
	GearService.Hurt(hum, math.min(F.Max, math.floor((speed - F.Safe) * F.PerSpeed + 0.5)))
end

function FallService.Init() end

function FallService.Start()
	Players.PlayerRemoving:Connect(function(p)
		peak[p] = nil
	end)
	task.spawn(function()
		while true do
			task.wait(F.Tick)
			for _, player in Players:GetPlayers() do
				local char = player.Character
				local hum = char and char:FindFirstChildOfClass("Humanoid")
				local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
				if not (hum and root) or hum.Health <= 0 then
					peak[player] = nil
					continue
				end
				local vy = root.AssemblyLinearVelocity.Y
				local top = peak[player] or 0
				if vy < -F.Safe then
					peak[player] = math.max(top, -vy)
				elseif top > 0 and vy > -8 then
					peak[player] = nil
					landed(player, hum, root, top)
				end
			end
		end
	end)
end

return FallService
