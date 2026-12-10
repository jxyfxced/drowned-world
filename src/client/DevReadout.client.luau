--!strict
-- Hidden developer readout (A-AI 2026-12-10, brother A: "read the numbers off a real phone in a couple of minutes").
-- Open/close: tap the "Day" label at the top Config.DEV_READOUT.Taps times quickly (phones), or Ctrl+Shift+F.
-- Shows: fps, frame time (avg / worst of the last second), CPU and GPU frame time, draw calls and triangles in view
-- (Stats.RenderBreakdown; "?" where the device does not report them), memory (total + Luau heap), data received per
-- second, instances, and whether lite mode is on. Also the worst fps seen since it opened, to catch spikes.
-- Display only, this device only; updates twice a second (costs next to nothing). Compare with Roblox's low-end
-- guidance: under ~1,000 draw calls and under ~1 million triangles in view (docs/perf.md).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Stats = game:GetService("Stats")
local UserInputService = game:GetService("UserInputService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local C = Config.DEV_READOUT
local player = Players.LocalPlayer

local gui = Instance.new("ScreenGui")
gui.Name = "DevReadout"
gui.ResetOnSpawn = false
gui.DisplayOrder = 100
gui.Enabled = false
gui.Parent = player:WaitForChild("PlayerGui")
local box = Instance.new("TextLabel")
box.Name = "Text"
box.AnchorPoint = Vector2.new(1, 1)
box.Position = UDim2.new(1, -8, 1, -96)
box.Size = UDim2.fromOffset(250, 176)
box.BackgroundColor3 = Color3.new(0, 0, 0)
box.BackgroundTransparency = 0.35
box.TextColor3 = Color3.new(1, 1, 1)
box.Font = Enum.Font.Code
box.TextSize = 14
box.TextXAlignment = Enum.TextXAlignment.Left
box.TextYAlignment = Enum.TextYAlignment.Top
box.Parent = gui
local pad = Instance.new("UIPadding")
pad.PaddingLeft = UDim.new(0, 6)
pad.PaddingTop = UDim.new(0, 4)
pad.Parent = box

-- frame times of the current half second
local frames, sum, worst = 0, 0, 0
local worstFps = math.huge
RunService.RenderStepped:Connect(function(dt)
	if not gui.Enabled then
		return
	end
	frames += 1
	sum += dt
	if dt > worst then
		worst = dt
	end
end)

local function render(): (string, string)
	local ok, draws, tris = pcall(function()
		local d, t = 0, 0
		for _, c in Stats:WaitForChild("RenderBreakdown", 0.1):GetChildren() do
			local tt, dd = string.match(c:GetValueString(), "(%d+) tris, (%d+) draws")
			d += tonumber(dd) or 0
			t += tonumber(tt) or 0
		end
		return d, t
	end)
	if ok and draws and draws > 0 then
		return tostring(draws), string.format("%dk", math.floor((tris :: number) / 1000))
	end
	local ok2, batches = pcall(function()
		return (Stats:FindFirstChild("FrameRateManager") :: any).Batches:GetValueString()
	end)
	return if ok2 then tostring(batches) else "?", "?"
end

local function ms(v: number?): string
	return if typeof(v) == "number" and v > 0 then string.format("%.1f", v * 1000) else "?"
end

local function update()
	if frames == 0 then
		return
	end
	local fps = frames / sum
	worstFps = math.min(worstFps, fps)
	local okCpu, cpu = pcall(function()
		return (Stats :: any).RenderCPUFrameTime
	end)
	local okGpu, gpu = pcall(function()
		return (Stats :: any).RenderGPUFrameTime
	end)
	local draws, tris = render()
	local heap = 0
	pcall(function()
		heap = Stats:GetMemoryUsageMbForTag(Enum.DeveloperMemoryTag.LuaHeap)
	end)
	box.Text = table.concat({
		string.format("FPS   %.0f  (worst %.0f)", fps, worstFps),
		string.format("Frame %.1f ms  max %.1f", sum / frames * 1000, worst * 1000),
		string.format("CPU %s ms  GPU %s ms", ms(if okCpu then cpu else nil), ms(if okGpu then gpu else nil)),
		string.format("Draws %s   Tris %s", draws, tris),
		string.format("Mem   %d MB  Lua %d MB", math.floor(Stats:GetTotalMemoryUsageMb()), math.floor(heap)),
		string.format("Recv  %.1f KB/s", Stats.DataReceiveKbps / 8),
		string.format("Inst  %d", Stats.InstanceCount),
		string.format("Lite  %s", if workspace:GetAttribute("LiteMode") then "on" else "off"),
	}, "\n")
	frames, sum, worst = 0, 0, 0
end

local function toggle()
	gui.Enabled = not gui.Enabled
	frames, sum, worst = 0, 0, 0
	worstFps = math.huge
	box.Text = "measuring..."
end

-- Hidden switch 1: tap the Day label quickly (works on phones).
task.spawn(function()
	local hud = player:WaitForChild("PlayerGui"):WaitForChild("HUD", 60)
	local day = hud and hud:WaitForChild("DayCounter", 30)
	if not (day and day:IsA("GuiObject")) then
		return
	end
	local taps: { number } = {}
	day.InputBegan:Connect(function(input)
		if input.UserInputType ~= Enum.UserInputType.Touch and input.UserInputType ~= Enum.UserInputType.MouseButton1 then
			return
		end
		local now = os.clock()
		table.insert(taps, now)
		while taps[1] and now - taps[1] > C.TapWindow do
			table.remove(taps, 1)
		end
		if #taps >= C.Taps then
			table.clear(taps)
			toggle()
		end
	end)
end)

-- Hidden switch 2: Ctrl+Shift+F on a keyboard.
UserInputService.InputBegan:Connect(function(input, processed)
	if processed or input.KeyCode ~= Enum.KeyCode.F then
		return
	end
	if UserInputService:IsKeyDown(Enum.KeyCode.LeftControl) and UserInputService:IsKeyDown(Enum.KeyCode.LeftShift) then
		toggle()
	end
end)

while true do
	task.wait(C.Every)
	if gui.Enabled then
		update()
	end
end
