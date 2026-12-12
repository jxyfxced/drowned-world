--!strict
-- A saved helper did their job (HelperJobService): its icon pops over the helper and flies to each player it helped,
-- with the job's sound. Server sets crew model attribute "JobPop" = "<icon>|<sound>|<userIds>|<n>".

local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")

local Audio = require(script.Parent:WaitForChild("Audio")) :: any
local ItemPop = require(script.Parent:WaitForChild("ItemPop"))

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
	-- Pulled something from the water (HelperJobService grab): it pops on the deck with a sparkle.
	crew:GetAttributeChangedSignal("GrabPop"):Connect(function()
		local item, at, n = ItemPop.Parse(crew:GetAttribute("GrabPop"))
		if item and at then
			ItemPop.Show(item, at, n)
		end
	end)
	-- Slacking (HELPER_JOBS.Slack): a big bobbing 💤 over their head until someone wakes them with their button.
	local zzz: BillboardGui? = nil
	local function slack()
		local npc = crew:FindFirstChild("Helper") :: Model?
		local on = crew:GetAttribute("Slacking") == true
		if on and npc and not zzz then
			local g = Instance.new("BillboardGui")
			g.Name = "Zzz"
			g.Size = UDim2.fromOffset(110, 56)
			g.StudsOffset = Vector3.new(0, 3.6, 0)
			g.AlwaysOnTop = true
			g.MaxDistance = 90
			g.LightInfluence = 0 -- readable at night too
			g.Adornee = npc:FindFirstChild("Head") :: BasePart? or npc.PrimaryPart
			local label = Instance.new("TextLabel")
			label.Size = UDim2.fromScale(1, 1)
			label.BackgroundTransparency = 1
			label.Font = Enum.Font.FredokaOne
			label.TextScaled = true
			label.TextColor3 = Color3.fromRGB(200, 225, 255)
			label.TextStrokeTransparency = 0.1
			label.Text = "💤 Lazy!"
			label.Parent = g
			g.Parent = npc
			zzz = g
			Audio.Play("Yawn", npc:GetPivot().Position, 0.9)
			task.spawn(function()
				local t = 0
				while zzz == g and g.Parent do
					t += task.wait()
					g.StudsOffset = Vector3.new(math.sin(t * 1.3) * 0.3, 3.6 + math.sin(t * 2.6) * 0.25, 0)
					label.Rotation = math.sin(t * 2) * 6
				end
			end)
		elseif not on and zzz then
			zzz:Destroy()
			zzz = nil
		end
	end
	crew:GetAttributeChangedSignal("Slacking"):Connect(slack)
	slack()
end

local folder = workspace:WaitForChild("Camps")
for _, c in folder:GetChildren() do
	watch(c)
end
folder.ChildAdded:Connect(function(c)
	task.defer(watch, c)
end)

-- A saved helper's work card (HelperJobService; brother A 2026-12-10: "you interact with them by upgrading them,
-- they only work with what you give"). Their job in a few words, their stars, their supply box, and two big
-- buttons: Give (their supplies from your bag) and Upgrade (coins + supplies). Level 3 shows what they make a day.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config")) :: any
local ItemInfo = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("ItemInfo"))
local UiTheme = require(script.Parent:WaitForChild("UiTheme"))
local helperEvent = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("Helper") :: RemoteEvent
local J = Config.HELPER_JOBS
local me = Players.LocalPlayer

local cardGui = Instance.new("ScreenGui")
cardGui.Name = "HelperCard"
cardGui.ResetOnSpawn = false
cardGui.DisplayOrder = 12
cardGui.IgnoreGuiInset = true
cardGui.Enabled = false
cardGui.Parent = me:WaitForChild("PlayerGui")

local open: Instance? = nil
local panel = Instance.new("Frame")
panel.AnchorPoint = Vector2.new(0.5, 0.5)
panel.Position = UDim2.fromScale(0.5, 0.52)
panel.Size = UDim2.fromOffset(460, 330)
panel.Parent = cardGui
local ribbon = UiTheme.Skin(cardGui, panel, "Helper", "⭐", function()
	cardGui.Enabled = false
	open = nil
end)

local function label(text: string, pos: UDim2, size: UDim2, ts: number): TextLabel
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.Position = pos
	l.Size = size
	l.Text = text
	l.TextColor3 = UiTheme.TEXT
	l.Font = UiTheme.TITLE_FONT
	l.TextSize = ts
	l.TextXAlignment = Enum.TextXAlignment.Left
	l.Parent = panel
	UiTheme.Text(l, ts)
	return l
end

local does = label("", UDim2.fromOffset(28, 34), UDim2.new(1, -160, 0, 40), 30)
local stars = label("", UDim2.fromOffset(28, 74), UDim2.new(1, -160, 0, 30), 26)
-- Their face (Portrait.luau: the same dressed model as on the raft), top right.
local Portrait = require(script.Parent:WaitForChild("Portrait"))
local face = Instance.new("Frame")
face.Name = "Face"
face.AnchorPoint = Vector2.new(1, 0)
face.Position = UDim2.new(1, -22, 0, 18)
face.Size = UDim2.fromOffset(104, 104)
face.BackgroundColor3 = Color3.fromRGB(150, 200, 235)
face.ClipsDescendants = true
face.ZIndex = 3
face.Parent = panel
Instance.new("UICorner", face).CornerRadius = UDim.new(0.2, 0)
UiTheme.Outline(face, Color3.fromRGB(255, 215, 80), 3)
local faceOf = ""
stars.TextColor3 = Color3.fromRGB(255, 215, 80)

-- The supply box: what they use, as a fill bar.
local barBack = Instance.new("Frame")
barBack.Position = UDim2.fromOffset(28, 116)
barBack.Size = UDim2.new(1, -56, 0, 40)
barBack.BackgroundColor3 = Color3.fromRGB(14, 14, 18)
barBack.Parent = panel
Instance.new("UICorner", barBack).CornerRadius = UDim.new(0, 12)
local barFill = Instance.new("Frame")
barFill.Size = UDim2.fromScale(0.5, 1)
barFill.BackgroundColor3 = Color3.fromRGB(110, 200, 110)
barFill.Parent = barBack
Instance.new("UICorner", barFill).CornerRadius = UDim.new(0, 12)
local barText = Instance.new("TextLabel")
barText.BackgroundTransparency = 1
barText.Size = UDim2.fromScale(1, 1)
barText.Font = UiTheme.TITLE_FONT
barText.TextSize = 24
barText.TextColor3 = UiTheme.TEXT
barText.ZIndex = 3
barText.Parent = barBack
UiTheme.Text(barText, 24)

local maxLine = label("", UDim2.fromOffset(28, 164), UDim2.new(1, -56, 0, 30), 22)
maxLine.TextColor3 = UiTheme.SOFT

local function bigButton(x: number, kind: string): TextButton
	local b = Instance.new("TextButton")
	b.AnchorPoint = Vector2.new(0.5, 1)
	b.Position = UDim2.new(x, 0, 1, -22)
	b.Size = UDim2.fromOffset(190, 76)
	b.Font = UiTheme.TITLE_FONT
	b.TextSize = 26
	b.TextColor3 = UiTheme.TEXT
	b.Parent = panel
	UiTheme.Chunky(b, kind)
	UiTheme.Text(b, 26)
	return b
end
local give = bigButton(0.27, "go")
local upgrade = bigButton(0.73, "main")

local function needIcon(need: string): string
	return if need == "Fish" then "🐟" else ItemInfo.Get(need).Icon
end

local function haveNeed(need: string): number
	if need ~= "Fish" then
		return tonumber(me:GetAttribute("Item_" .. need)) or 0
	end
	local n = 0
	for name in Config.FISH_TYPES do
		n += tonumber(me:GetAttribute("Item_" .. name)) or 0
	end
	return n
end

local function refresh()
	local crew = open
	if not crew or not crew.Parent then
		cardGui.Enabled = false
		return
	end
	local name = tostring(crew:GetAttribute("Crew"))
	local job = J.Jobs[name]
	if not job then
		return
	end
	local lv = tonumber(crew:GetAttribute("Level")) or 1
	local box = tonumber(crew:GetAttribute("Box")) or 0
	local boxMax = tonumber(crew:GetAttribute("BoxMax")) or J.Box[1]
	ribbon.Text = `{job.Icon}  {name}`
	if faceOf ~= name then
		faceOf = name
		face:ClearAllChildren()
		Instance.new("UICorner", face).CornerRadius = UDim.new(0.2, 0)
		UiTheme.Outline(face, Color3.fromRGB(255, 215, 80), 3)
		Portrait.Make(face, name, { zIndex = 4 })
	end
	does.Text = `{job.Icon} {job.Does}`
	stars.Text = string.rep("★", lv) .. string.rep("☆", J.Levels - lv)
	local icon = needIcon(job.Needs)
	barFill.Size = UDim2.fromScale(math.clamp(box / math.max(boxMax, 1), 0.04, 1), 1)
	barFill.BackgroundColor3 = if box <= 0 then Color3.fromRGB(220, 80, 70) else Color3.fromRGB(110, 200, 110)
	barText.Text = if box <= 0 then `{icon} Empty! Give me some` else `{icon} {box} / {boxMax}`
	local made = tonumber(crew:GetAttribute("Made")) or 0
	maxLine.Text = if lv >= J.Levels then `{job.Max.Icon} {job.Max.Says}: {made}/{job.Max.PerDay} today`
		else `🔒 ★★★: {job.Max.Says}`
	local mine = haveNeed(job.Needs)
	give.Text = `Give {icon} {math.min(mine, boxMax - box)}`
	give.AutoButtonColor = mine > 0 and box < boxMax
	give.BackgroundTransparency = if mine > 0 and box < boxMax then 0 else 0.5
	local cost = job.Upgrade[lv]
	if cost then
		upgrade.Text = `⭐ 💰{cost.Coins} {icon}{cost.Need}`
		local coins = tonumber(me:GetAttribute("Item_Coins")) or 0
		upgrade.BackgroundTransparency = if coins >= cost.Coins and mine >= cost.Need then 0 else 0.5
	else
		upgrade.Text = "⭐ MAX"
		upgrade.BackgroundTransparency = 0.5
	end
end

give.Activated:Connect(function()
	if open then
		helperEvent:FireServer("Give", open)
	end
end)
upgrade.Activated:Connect(function()
	if open then
		helperEvent:FireServer("Upgrade", open)
	end
end)

local watchConn: RBXScriptConnection? = nil
helperEvent.OnClientEvent:Connect(function(action: string, a: any, b: any)
	if action == "Open" and typeof(a) == "Instance" then
		open = a
		if watchConn then
			watchConn:Disconnect()
		end
		watchConn = a.AttributeChanged:Connect(refresh)
		refresh()
		cardGui.Enabled = true
	elseif action == "Result" then
		local text = tostring(b or "")
		does.Text = if a then `✅ {text}` else `❌ {text}`
		task.delay(1.2, refresh)
	end
end)
me.AttributeChanged:Connect(function(attr)
	if cardGui.Enabled and string.sub(attr, 1, 5) == "Item_" then
		refresh()
	end
end)
-- Walk away: the card closes.
task.spawn(function()
	while true do
		task.wait(0.5)
		local crew = open
		if cardGui.Enabled and crew then
			local npc = crew:FindFirstChild("Helper") :: Model?
			local root = me.Character and me.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
			if not npc or not root or (root.Position - npc:GetPivot().Position).Magnitude > 24 then
				cardGui.Enabled = false
				open = nil
			end
		end
	end
end)
