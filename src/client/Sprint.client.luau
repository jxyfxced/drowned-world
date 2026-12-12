--!strict
-- Sprint (A-AI, 2026-12-09). Hold Shift to run (phones: the Run button turns running on/off). The server sets the
-- speed and makes you thirstier/hungrier while you run (SurvivalService, Config SPRINT); this only asks, and
-- widens the camera a little while you run so it feels fast.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local HudBus = require(script.Parent:WaitForChild("HudBus"))

local S = Config.SPRINT
if not S or not S.Enabled then
	return
end

local player = Players.LocalPlayer
local remote = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("Sprint") :: RemoteEvent

local wanted = false
local function ask(on: boolean)
	if on == wanted then
		return
	end
	wanted = on
	remote:FireServer(on)
end

UserInputService.InputBegan:Connect(function(input: InputObject, processed: boolean)
	if processed then
		return
	end
	if input.KeyCode == Enum.KeyCode.LeftShift or input.KeyCode == Enum.KeyCode.ButtonL3 then
		local hum = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
		if hum and hum.SeatPart then
			return -- sitting (a boat's wheel: Shift is the boost there, BoatHud.client)
		end
		ask(true)
	end
end)
UserInputService.InputEnded:Connect(function(input: InputObject)
	if input.KeyCode == Enum.KeyCode.LeftShift then
		ask(false)
	elseif input.KeyCode == Enum.KeyCode.ButtonL3 then
		-- Gamepad: click the stick to run until you stop moving (below).
	end
end)

-- Phones: the Run button toggles.
HudBus.RegisterAction("Sprint", function(down: boolean)
	if down then
		ask(not wanted)
	end
end)

-- The server can stop you (too thirsty, respawn): follow it.
player:GetAttributeChangedSignal("Sprinting"):Connect(function()
	if player:GetAttribute("Sprinting") ~= true then
		wanted = false
	end
	HudBus.SetState("Sprinting", player:GetAttribute("Sprinting") == true)
end)

-- Stop running when you stand still (gamepad/phone toggle), and the camera kick.
local camera = workspace.CurrentCamera
local kick = 0
RunService.RenderStepped:Connect(function(dt: number)
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local running = player:GetAttribute("Sprinting") == true and hum ~= nil and hum.MoveDirection.Magnitude > 0.1
	if wanted and hum and hum.MoveDirection.Magnitude < 0.05 and not UserInputService:IsKeyDown(Enum.KeyCode.LeftShift) then
		ask(false)
	end
	local goal = if running and player:GetAttribute("InCutscene") == nil then S.FovKick else 0
	local before = kick
	kick += (goal - kick) * math.min(1, dt * 6)
	camera = workspace.CurrentCamera
	if camera and math.abs(kick - before) > 1e-3 then
		camera.FieldOfView += kick - before
	end
end)
