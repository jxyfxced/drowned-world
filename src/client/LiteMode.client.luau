--!strict
-- Lite mode for slow phones (brother A 2026-12-10: "make sure the game isn't laggy, low frames at all, needs to run
-- well on all devices, especially mobile"). The game already runs at 60 on a PC (measured 2026-12-10: <1 ms of
-- scripts a frame, one shadow light, ~190 small particle effects, map streaming on). This watches the real frame
-- rate: when it stays under Config.LITE_MODE.BelowFps for a few seconds, it turns off the costly screen effects on
-- this device only (sun shadows, bloom, sun rays, far blur). Nothing about the game changes, only the look.
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local C = Config.LITE_MODE

local frames = 0
RunService.RenderStepped:Connect(function()
	frames += 1
end)

local function goLite()
	Lighting.GlobalShadows = false
	for _, e in Lighting:GetChildren() do
		if e:IsA("BloomEffect") or e:IsA("SunRaysEffect") or e:IsA("DepthOfFieldEffect") then
			e.Enabled = false -- cutscenes put the far blur back to what it was (now off)
		end
	end
	workspace:SetAttribute("LiteMode", true) -- other client scripts may read it
end

task.spawn(function()
	task.wait(C.Warmup) -- loading and the intro stutter on every device
	local slow = 0
	while true do
		frames = 0
		task.wait(1)
		if frames < C.BelowFps then
			slow += 1
			if slow >= C.SlowSeconds then
				goLite()
				return
			end
		else
			slow = 0
		end
	end
end)
