--!strict
-- Far-away sparkles off (A-AI 2026-12-10, brother A: "a lot more FPS drops"). Measured in the real place: ~85 sunken chests
-- (smoke bubbles, 4-6 s each) + ~30 sea-loot mists kept ~180 emitters running all over the map: 26.7 fps with them,
-- 35.6 without. Here each client keeps only the ones near its camera on (Config.FX_CULL). Looks only: the server still
-- owns whether a chest is open (attribute "Open" on the chest model), so an open chest stays off.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local C = Config.FX_CULL

local function wanted(e: ParticleEmitter, camPos: Vector3): boolean
	local part = e.Parent
	if not (part and part:IsA("BasePart")) then
		return false
	end
	local model = part:FindFirstAncestorWhichIsA("Model")
	if model and model:GetAttribute("Open") == true then
		return false
	end
	local reach = if workspace:GetAttribute("LiteMode") then C.Distance * C.LiteShare else C.Distance
	return (part.Position - camPos).Magnitude <= reach
end

while true do
	task.wait(C.Every)
	local camPos = workspace.CurrentCamera.CFrame.Position
	for _, name in C.Folders do
		local folder = workspace:FindFirstChild(name)
		if folder then
			for _, d in folder:GetDescendants() do
				if d:IsA("ParticleEmitter") then
					local on = wanted(d, camPos)
					if d.Enabled ~= on then
						d.Enabled = on
					end
				end
			end
		end
	end
end
