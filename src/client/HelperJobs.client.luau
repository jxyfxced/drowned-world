--!strict
-- A saved helper did their job (HelperJobService): its icon pops over the helper and flies to each player it helped,
-- with the job's sound. Server sets crew model attribute "JobPop" = "<icon>|<sound>|<userIds>|<n>".

local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")

local Audio = require(script.Parent:WaitForChild("Audio")) :: any

local function icon(text: string, from: Vector3): (Part, BillboardGui)
	local p = Instance.new("Part")
	p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch = true, false, false, false
	p.Transparency = 1
	p.Size = Vector3.new(0.2, 0.2, 0.2)
	p.Position = from
	local gui = Instance.new("BillboardGui")
	gui.Size = UDim2.fromOffset(84, 84)
	gui.AlwaysOnTop = true
	gui.Parent = p
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Size = UDim2.fromScale(1, 1)
	label.Text = text
	label.TextScaled = true
	label.Parent = gui
	p.Parent = workspace
	return p, gui
end

local function pop(crew: Instance)
	local value = crew:GetAttribute("JobPop")
	local npc = crew:FindFirstChild("Helper") :: Model?
	if typeof(value) ~= "string" or not npc then
		return
	end
	local parts = string.split(value, "|")
	local text, sound, ids = parts[1], parts[2], string.split(parts[3] or "", ",")
	local head = npc:FindFirstChild("Head") :: BasePart?
	local from = if head then head.Position + Vector3.new(0, 2, 0) else npc:GetPivot().Position + Vector3.new(0, 4, 0)
	Audio.Play(sound, from)
	for _, id in ids do
		local player = Players:GetPlayerByUserId(tonumber(id) or 0)
		local char = player and player.Character
		local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
		if root then
			task.spawn(function()
			local p, gui = icon(text, from)
			local to = root.Position + Vector3.new(0, 3.5, 0)
			local up = TweenService:Create(p, TweenInfo.new(0.35, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Position = from + Vector3.new(0, 1.5, 0) })
			up:Play()
			up.Completed:Wait()
			task.wait(0.7) -- hold over the helper so you see who helped
			TweenService:Create(p, TweenInfo.new(0.7, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Position = to }):Play()
			task.delay(0.7, function()
				TweenService:Create(gui, TweenInfo.new(0.4), { Size = UDim2.fromOffset(110, 110) }):Play()
				local label = gui:FindFirstChildOfClass("TextLabel")
				if label then
					TweenService:Create(label, TweenInfo.new(0.4), { TextTransparency = 1 }):Play()
				end
				task.delay(0.45, function()
					p:Destroy()
				end)
			end)
			end)
		end
	end
end

local function watch(crew: Instance)
	if crew:GetAttribute("Crew") == nil then
		return
	end
	crew:GetAttributeChangedSignal("JobPop"):Connect(function()
		task.spawn(pop, crew)
	end)
end

local folder = workspace:WaitForChild("Camps")
for _, c in folder:GetChildren() do
	watch(c)
end
folder.ChildAdded:Connect(function(c)
	task.defer(watch, c)
end)
