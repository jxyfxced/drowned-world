--!strict
-- Objective card + world beam (ideas.md #3). Display only: ObjectiveService on the server decides the step
-- (Player attribute "ObjectiveStep", 0 = off) and pays the reward; this draws:
--   * a card top-left: "FIRST DAYS 2/6", the step, its progress and reward; × asks the server to turn it off.
--   * a light beam (only you see it) on the step's target: floating plank, your raft, its bench or a fishing spot.
--   * a pulsing HUD button for steps done in a panel (Craft).
-- Steps and numbers: Config "-- Objective card".

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local Audio = require(script.Parent:WaitForChild("Audio"))

type Step = { Text: string, Attr: string, Need: number, Target: string?, Button: string?, Reward: { [string]: number }? }

local STEPS = Config.OBJECTIVE_STEPS :: { Step }
local DARK = Color3.fromRGB(25, 25, 31)
local LIGHT = Color3.fromRGB(235, 245, 255)
local GOLD = Color3.fromRGB(255, 225, 140)
local GREEN = Color3.fromRGB(120, 230, 130)

local player = Players.LocalPlayer
local remote = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("Objective") :: RemoteEvent
local rafts = workspace:WaitForChild("Rafts")

-- Card ------------------------------------------------------------------------------------------

local gui = Instance.new("ScreenGui")
gui.Name = "ObjectiveCard"
gui.ResetOnSpawn = false
gui.DisplayOrder = 2
gui.Parent = player:WaitForChild("PlayerGui")

local UiTheme = require(script.Parent:WaitForChild("UiTheme"))
local card = Instance.new("Frame")
card.Name = "Card"
card.Position = UDim2.fromOffset(16, 70) -- top-left under the Roblox bar; HudLayout moves crew portraits below it
card.Size = UDim2.fromOffset(290, 88)
card.Visible = false
card.Parent = gui
local cardScale = Instance.new("UIScale")
cardScale.Parent = card
local cardCorner = Instance.new("UICorner")
cardCorner.CornerRadius = UDim.new(0, 16)
cardCorner.Parent = card
-- Chunky card (UiTheme): glossy sea blue, thick dark outline, shine on top.
UiTheme.Gloss(card, Color3.fromRGB(70, 160, 230), Color3.fromRGB(30, 90, 170))
local cardStroke = UiTheme.Outline(card, UiTheme.INK, 4)
UiTheme.Shine(card, 14)

-- Thin animated progress bar along the bottom edge for instant visual feedback (D1 onboarding polish)
local progBg = Instance.new("Frame")
progBg.Name = "ProgressBg"
progBg.AnchorPoint = Vector2.new(0.5, 1)
progBg.Position = UDim2.new(0.5, 0, 1, -6)
progBg.Size = UDim2.new(1, -24, 0, 5)
progBg.BackgroundColor3 = DARK
progBg.BackgroundTransparency = 0.35
progBg.BorderSizePixel = 0
progBg.Parent = card
local progBgCorner = Instance.new("UICorner")
progBgCorner.CornerRadius = UDim.new(1, 0)
progBgCorner.Parent = progBg
local progFill = Instance.new("Frame")
progFill.Name = "Fill"
progFill.Size = UDim2.fromScale(0, 1)
progFill.BackgroundColor3 = GOLD
progFill.BorderSizePixel = 0
progFill.Parent = progBg
local progFillCorner = Instance.new("UICorner")
progFillCorner.CornerRadius = UDim.new(1, 0)
progFillCorner.Parent = progFill

local function label(name: string, y: number, height: number, size: number, font: Enum.Font, color: Color3): TextLabel
	local l = Instance.new("TextLabel")
	l.Name = name
	l.Position = UDim2.fromOffset(12, y)
	l.Size = UDim2.new(1, -40, 0, height)
	l.BackgroundTransparency = 1
	l.Font = font
	l.TextSize = size
	l.TextColor3 = color
	l.TextXAlignment = Enum.TextXAlignment.Left
	l.TextTruncate = Enum.TextTruncate.AtEnd
	l.Parent = card
	return l
end

local header = label("Header", 6, 14, 12, Enum.Font.FredokaOne, GOLD)
local stepLabel = label("Step", 22, 34, 16, Enum.Font.FredokaOne, LIGHT)
UiTheme.Text(header, 13)
header.TextColor3 = GOLD
UiTheme.Text(stepLabel, 17)
stepLabel.TextWrapped = true
stepLabel.TextTruncate = Enum.TextTruncate.None
stepLabel.TextYAlignment = Enum.TextYAlignment.Top
local rewardLabel = label("Reward", 60, 16, 13, Enum.Font.FredokaOne, GOLD)
UiTheme.Text(rewardLabel, 14)
rewardLabel.TextColor3 = GOLD

local close = Instance.new("TextButton")
close.Name = "Dismiss"
close.AnchorPoint = Vector2.new(1, 0)
close.Position = UDim2.new(1, -6, 0, 4)
close.Size = UDim2.fromOffset(22, 22)
close.BackgroundTransparency = 1
close.Font = Enum.Font.GothamBold
close.TextSize = 16
close.TextColor3 = LIGHT
close.TextTransparency = 0.4
close.Text = "×"
close.Parent = card
close.Activated:Connect(function()
	remote:FireServer("Dismiss")
end)

local GoalProgress = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("GoalProgress"))
local function progress(attr: string): number
	local leaderId = player:GetAttribute("CrewLeaderId")
	local raft = (if typeof(leaderId) == "number" then rafts:FindFirstChild(`Raft_{leaderId}`) else nil)
		or rafts:FindFirstChild(`Raft_{player.UserId}`)
	return GoalProgress.Get(player, attr, raft)
end

local function rewardText(reward: { [string]: number }?): string
	if not reward then
		return ""
	end
	local parts = {}
	for item, amount in reward do
		table.insert(parts, `+{amount} {item}`)
	end
	table.sort(parts)
	return table.concat(parts, "  ")
end

local function currentStep(): (number, Step?)
	local index = player:GetAttribute("ObjectiveStep")
	if typeof(index) ~= "number" or index < 1 then
		return 0, nil
	end
	return index, STEPS[index]
end

local doneUntil = 0
local lastStepIndex = 0
local lastHave = 0

local function popCard(scaleBoost: number, flashColor: Color3?)
	cardScale.Scale = scaleBoost
	TweenService:Create(cardScale, TweenInfo.new(0.32, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
	if flashColor and cardStroke then
		cardStroke.Color = flashColor
		TweenService:Create(cardStroke, TweenInfo.new(0.65, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Color = UiTheme.INK }):Play()
	end
end

local function starterDots(index: number): string
	local parts = {}
	for i = 1, 3 do
		table.insert(parts, if i < index then "✓" elseif i == index then "●" else "○")
	end
	return table.concat(parts, " ")
end

local function refreshCard()
	if player:GetAttribute("InLobby") == true or player:GetAttribute("InCutscene") ~= nil then
		card.Visible = false
		return
	end
	if os.clock() < doneUntil then
		return -- the "Done!" flash is showing
	end
	local index, step = currentStep()
	if not step then
		card.Visible = false
		return
	end
	header.Text = if index <= 3 then `START  {starterDots(index)}` else `GOAL {index}/{#STEPS}`
	local have = math.min(progress(step.Attr), step.Need)
	if index == lastStepIndex and have > lastHave and step.Need > 1 then
		popCard(1.04, GOLD)
		Audio.Play("Pickup", nil, 1.15)
	end
	lastStepIndex = index
	lastHave = have
	stepLabel.TextColor3 = LIGHT
	stepLabel.Text = if step.Need > 1 and (step :: any).Count ~= false then `{step.Text}  {have}/{step.Need}` else step.Text
	local reward = rewardText(step.Reward)
	rewardLabel.Text = if reward ~= "" then `🎁 {reward}` else ""
	local frac = if step.Need > 0 then math.clamp(have / step.Need, 0, 1) else 0
	progFill.BackgroundColor3 = GOLD
	TweenService:Create(progFill, TweenInfo.new(0.25, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Size = UDim2.fromScale(frac, 1),
	}):Play()
	card.Visible = true
end

remote.OnClientEvent:Connect(function(action: any, index: any, reward: any)
	if action ~= "Done" or typeof(index) ~= "number" or not STEPS[index] then
		return
	end
	if player:GetAttribute("InLobby") == true or player:GetAttribute("InCutscene") ~= nil then
		return
	end
	doneUntil = os.clock() + Config.OBJECTIVE_DONE_SECONDS
	header.Text = if index <= 3 then `START  {starterDots(index + 1)}` else `GOAL {index}/{#STEPS}`
	stepLabel.TextColor3 = GREEN
	stepLabel.Text = `✓ Done! {STEPS[index].Text}`
	rewardLabel.Text = if typeof(reward) == "string" and reward ~= "" then `🎁 Got {reward}` else ""
	progFill.BackgroundColor3 = GREEN
	TweenService:Create(progFill, TweenInfo.new(0.25, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Size = UDim2.fromScale(1, 1),
	}):Play()
	popCard(1.1, GREEN)
	Audio.Play("Sparkle")
	card.Visible = true
	task.delay(Config.OBJECTIVE_DONE_SECONDS + 0.05, refreshCard)
end)

player.AttributeChanged:Connect(refreshCard)
refreshCard()
task.spawn(function() -- raft goals (fire level, places, floors) change on the raft
	while true do
		task.wait(1.5)
		refreshCard()
	end
end)

-- HUD button pulse (steps done in a panel) ------------------------------------------------------------

local pulseStroke: UIStroke? = nil
local pulseTween: Tween? = nil

local function stopPulse()
	if pulseTween then
		pulseTween:Cancel()
		pulseTween = nil
	end
	if pulseStroke then
		pulseStroke:Destroy()
		pulseStroke = nil
	end
end

local function refreshPulse()
	stopPulse()
	if player:GetAttribute("InLobby") == true or player:GetAttribute("InCutscene") ~= nil then
		return
	end
	local _, step = currentStep()
	if not step or not step.Button then
		return
	end
	local hud = player.PlayerGui:FindFirstChild("HudLayout")
	local button = hud and hud:FindFirstChild(step.Button, true) -- top row or the right-side pair
	if not button then
		return
	end
	local stroke = Instance.new("UIStroke")
	stroke.Name = "ObjectivePulse"
	stroke.Color = GOLD
	stroke.Thickness = 3
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Parent = button
	pulseStroke = stroke
	local tween = TweenService:Create(stroke, TweenInfo.new(0.7, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true), {
		Transparency = 0.85,
	})
	tween:Play()
	pulseTween = tween
end

player:GetAttributeChangedSignal("ObjectiveStep"):Connect(refreshPulse)
player:GetAttributeChangedSignal("InLobby"):Connect(refreshPulse)
player:GetAttributeChangedSignal("InCutscene"):Connect(refreshPulse)
task.delay(1, refreshPulse) -- HudLayout may build its buttons after this script starts

-- World beam (only this player sees it) -----------------------------------------------------------------

local beam = Instance.new("Part")
beam.Name = "ObjectiveBeam"
beam.Shape = Enum.PartType.Cylinder
beam.Size = Vector3.new(Config.OBJECTIVE_BEAM_HEIGHT, Config.OBJECTIVE_BEAM_WIDTH, Config.OBJECTIVE_BEAM_WIDTH)
beam.Anchored = true
beam.CanCollide = false
beam.CanQuery = false
beam.CanTouch = false
beam.CastShadow = false
beam.Material = Enum.Material.Neon
beam.Color = Config.OBJECTIVE_BEAM_COLOR
beam.Transparency = 1
beam.Parent = workspace.CurrentCamera -- local only: not replicated, not hit by raycasts
local light = Instance.new("PointLight")
light.Color = Config.OBJECTIVE_BEAM_COLOR
light.Range = 14
light.Brightness = 2
light.Enabled = false
light.Parent = beam
local mark = Instance.new("BillboardGui")
mark.Name = "Mark"
mark.Size = UDim2.fromOffset(40, 40)
mark.StudsOffsetWorldSpace = Vector3.new(0, Config.OBJECTIVE_BEAM_HEIGHT / 2 + 3, 0) -- "!" on top of the beam
mark.AlwaysOnTop = true
mark.Enabled = false
mark.Parent = beam
local bang = Instance.new("TextLabel")
bang.Size = UDim2.fromScale(1, 1)
bang.BackgroundTransparency = 1
bang.Font = Enum.Font.GothamBlack
bang.TextScaled = true
bang.TextColor3 = Config.OBJECTIVE_BEAM_COLOR
bang.TextStrokeTransparency = 0.3
bang.Text = "!"
bang.Parent = mark

-- The crew's raft (its leader's), else our own; same rule as RaftBuild.client.luau.
local function myRaft(): Model?
	local leaderId = player:GetAttribute("CrewLeaderId")
	local raft = (if typeof(leaderId) == "number" then rafts:FindFirstChild(`Raft_{leaderId}`) else nil)
		or rafts:FindFirstChild(`Raft_{player.UserId}`)
	if raft and raft:IsA("Model") then
		return raft
	end
	return nil
end

local function coreOf(raft: Model): BasePart?
	if raft.PrimaryPart then
		return raft.PrimaryPart
	end
	for _, piece in raft:GetChildren() do
		if piece:IsA("BasePart") and piece:GetAttribute("PieceType") == "Core" then
			return piece
		end
	end
	return nil
end

local function nearest(parts: { BasePart }, from: Vector3): BasePart?
	local best, bestDistance = nil, math.huge
	for _, part in parts do
		local d = (part.Position - from).Magnitude
		if d < bestDistance then
			best, bestDistance = part, d
		end
	end
	return best
end

local function targetPosition(kind: string, from: Vector3): Vector3?
	if kind == "Debris" then
		local folder = workspace:FindFirstChild("FloatingDebris")
		if not folder then
			return nil
		end
		local planks, any = {}, {}
		for _, part in folder:GetChildren() do
			if part:IsA("BasePart") and part:GetAttribute("HookedBy") == nil then
				table.insert(any, part)
				if part:GetAttribute("Item") == "Plank" then
					table.insert(planks, part)
				end
			end
		end
		local found = nearest(if #planks > 0 then planks else any, from)
		return found and found.Position
	end
	local raft = myRaft()
	local core = raft and coreOf(raft)
	if not raft or not core then
		return nil
	end
	if kind == "Place" then
		-- the nearest place your crew hasn't found yet: the beam pulls you off the raft to explore
		local ox, oz = raft:GetAttribute("OriginX"), raft:GetAttribute("OriginZ")
		if typeof(ox) ~= "number" or typeof(oz) ~= "number" then
			return nil
		end
		local Places = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Places"))
		local best: Vector3?, bestD = nil, math.huge
		for _, entry in Places.List() do
			if raft:GetAttribute("Found_" .. entry.Name) ~= true then
				local c = (Places.TownOf(raft) or Vector3.new(ox, 0, oz)) + Places.Offset(entry.Bearing, entry.Distance)
				local d = (Vector3.new(c.X, from.Y, c.Z) - from).Magnitude
				if d < bestD then
					best, bestD = Vector3.new(c.X, 2, c.Z), d
				end
			end
		end
		return best
	elseif kind == "Fire" then
		local fire = raft:FindFirstChild("FireCore", true) :: BasePart?
		return if fire and fire:IsA("BasePart") then fire.Position else core.Position
	elseif kind == "Raft" then
		return core.Position
	elseif kind == "Water" then
		return core.Position + Vector3.new(Config.OBJECTIVE_WATER_OFFSET, -1, 0)
	elseif kind == "Bench" then
		local benches = {}
		for _, d in raft:GetDescendants() do
			if d:IsA("BasePart") and d.Name == "Bench" then
				table.insert(benches, d)
			end
		end
		local found = nearest(benches, from)
		return found and found.Position
	end
	return nil
end

local shown = false
local function show(on: boolean)
	on = on and Config.OBJECTIVE_BEAM_ENABLED == true
	if on == shown then
		return
	end
	shown = on
	light.Enabled = on
	mark.Enabled = on
	TweenService:Create(beam, TweenInfo.new(0.4), { Transparency = if on then 0.55 else 1 }):Play()
end

RunService.Heartbeat:Connect(function()
	if Config.OBJECTIVE_BEAM_ENABLED ~= true then
		show(false)
		return
	end
	local _, step = currentStep()
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local target = if step and step.Target and root then targetPosition(step.Target, root.Position) else nil
	if not target or not root then
		show(false)
		return
	end
	local flat = Vector3.new(target.X - root.Position.X, 0, target.Z - root.Position.Z)
	beam.CFrame = CFrame.new(target + Vector3.new(0, Config.OBJECTIVE_BEAM_HEIGHT / 2, 0)) * CFrame.Angles(0, 0, math.pi / 2)
	show(flat.Magnitude > Config.OBJECTIVE_BEAM_HIDE_DISTANCE)
end)
