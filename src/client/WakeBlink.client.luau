--!strict
-- Waking up on the raft (brother A 2026-12-10: "when waking up on raft, full screen, blink eyes open"): when you
-- land on the raft (leaving the Dock, after any movie) and after each respawn at sea, the screen starts black and two
-- eyelids blink open twice, with a soft blur that clears. Display only.

local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")

local player = Players.LocalPlayer

local gui = Instance.new("ScreenGui")
gui.Name = "WakeBlink"
gui.IgnoreGuiInset = true
gui.ResetOnSpawn = false
gui.DisplayOrder = 50
gui.Enabled = false
gui.Parent = player:WaitForChild("PlayerGui")

-- An eyelid: a black frame much wider than the screen with big round corners, so the opening between the two lids is
-- an eye shape. "open" 0 = shut (each lid covers half the screen), 1 = fully open (lids off screen).
local function lid(top: boolean): Frame
	local f = Instance.new("Frame")
	f.Name = if top then "Top" else "Bottom"
	f.AnchorPoint = Vector2.new(0.5, if top then 1 else 0)
	f.Size = UDim2.fromScale(1.6, 0.75)
	f.BackgroundColor3 = Color3.new(0, 0, 0)
	f.BorderSizePixel = 0
	f.Parent = gui
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0.5, 0)
	c.Parent = f
	return f
end
local top, bottom = lid(true), lid(false)
local back = Instance.new("Frame") -- fills the corners the round lids leave while shut
back.Size = UDim2.fromScale(1, 1)
back.BackgroundColor3 = Color3.new(0, 0, 0)
back.BorderSizePixel = 0
back.ZIndex = 0
back.Parent = gui

local function place(open: number): ({ Position: UDim2 }, { Position: UDim2 })
	-- shut: the lids meet a bit past the middle (they overlap); open: they leave the screen
	local gap = open * 0.55
	return { Position = UDim2.fromScale(0.5, 0.52 - gap) }, { Position = UDim2.fromScale(0.5, 0.48 + gap) }
end

local function to(open: number, seconds: number, style: Enum.EasingStyle?)
	local a, b = place(open)
	local info = TweenInfo.new(seconds, style or Enum.EasingStyle.Sine, Enum.EasingDirection.InOut)
	TweenService:Create(top, info, a):Play()
	local t = TweenService:Create(bottom, info, b)
	t:Play()
	t.Completed:Wait()
end

local running = false
local function blink()
	if running then
		return
	end
	running = true
	gui.Enabled = true
	back.BackgroundTransparency = 0
	local a, b = place(0)
	top.Position, bottom.Position = a.Position, b.Position
	local blur = Instance.new("BlurEffect")
	blur.Name = "WakeBlur"
	blur.Size = 24
	blur.Parent = Lighting
	task.wait(0.5)
	back.BackgroundTransparency = 1
	to(0.35, 0.45) -- a sleepy peek
	task.wait(0.25)
	to(0, 0.18) -- blink
	task.wait(0.2)
	TweenService:Create(blur, TweenInfo.new(1.2), { Size = 0 }):Play()
	to(0.7, 0.4)
	to(0.45, 0.15) -- a quick flutter
	to(1.05, 0.55, Enum.EasingStyle.Quad) -- wide awake
	task.wait(0.6)
	blur:Destroy()
	gui.Enabled = false
	running = false
end

-- Wait out any movie, then blink once the character is standing on the raft.
local function wakeSoon()
	task.spawn(function()
		task.wait(1) -- a movie may start a moment after the boat leaves
		for _ = 1, 120 do
			if player:GetAttribute("InCutscene") == nil then
				break
			end
			task.wait(0.5)
		end
		if player:GetAttribute("InLobby") ~= true then
			blink()
		end
	end)
end

local wasInLobby = player:GetAttribute("InLobby") == true
player:GetAttributeChangedSignal("InLobby"):Connect(function()
	local now = player:GetAttribute("InLobby") == true
	if wasInLobby and not now then
		wakeSoon()
	end
	wasInLobby = now
end)
player.CharacterAdded:Connect(function()
	-- a respawn at sea is waking up again (not the first spawn on the Dock)
	if player:GetAttribute("InLobby") ~= true and player:GetAttribute("DataLoaded") == true then
		wakeSoon()
	end
end)
