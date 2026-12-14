--!strict
-- Kid tips (brother A 2026-12-12 play-test: "at any point in days 1-3 the player sees what to do next"; items 24, 28).
-- Display only: everything here reads replicated state; the server decides all game rules.
--   * One short tip chip (big icon + a few words) the first time something happens, each once per session:
--     first hungry / thirsty, first night, first time in the water, first planks in the bag, each starter job's "why"
--     (Config.OBJECTIVE_WHY), each danger's "why" the first time its edge warning shows (Config.DANGER_WHY, via
--     EdgeWarn.Shown), each place's "why" the first time you find it (Config.PLACE_WHY, Remotes.Discovery).
--     Some tips are Mom's radio calls instead (Config.MOM.Calls): "📻 Mom: <line>", spoken in her voice.
--   * Edge arrows (EdgeWarn guide cues): your snack crate (EarlyFoodService), the first helper to rescue
--     (CampService camp attribute "First"), and home (your raft) when it is far and off screen.
--   * Why you went down: a big icon + 2 words over the Downed screen (player attributes HurtBy / HurtAt).

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config")) :: any
local EdgeWarn = require(script.Parent:WaitForChild("EdgeWarn"))
local HomeIcon = require(script.Parent:WaitForChild("HomeIcon")) :: any
local Voice = require(script.Parent:WaitForChild("Voice"))

local player = Players.LocalPlayer
local T = Config.KID_TIPS

-- Tip chip --------------------------------------------------------------------------------------------------------

local gui = Instance.new("ScreenGui")
gui.Name = "KidTips"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = true
gui.DisplayOrder = 6
gui.Parent = player:WaitForChild("PlayerGui")

local chip = Instance.new("TextLabel")
chip.Name = "Tip"
chip.AnchorPoint = Vector2.new(0.5, 1)
chip.Position = UDim2.fromScale(0.5, 0.72)
chip.Size = UDim2.fromScale(0.6, 0.065)
chip.BackgroundColor3 = Color3.fromRGB(28, 30, 46)
chip.BackgroundTransparency = 0.15
chip.TextColor3 = Color3.new(1, 1, 1)
chip.Font = Enum.Font.FredokaOne
chip.TextScaled = true
chip.Visible = false
chip.Parent = gui
local corner = Instance.new("UICorner")
corner.CornerRadius = UDim.new(0.5, 0)
corner.Parent = chip
local stroke = Instance.new("UIStroke")
stroke.Color = Color3.fromRGB(255, 215, 90)
stroke.Thickness = 2
stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
stroke.Parent = chip
local pad = Instance.new("UIPadding")
pad.PaddingLeft = UDim.new(0, 14)
pad.PaddingRight = UDim.new(0, 14)
pad.PaddingTop = UDim.new(0, 4)
pad.PaddingBottom = UDim.new(0, 4)
pad.Parent = chip
local cap = Instance.new("UITextSizeConstraint")
cap.MaxTextSize = 30
cap.Parent = chip
local limit = Instance.new("UISizeConstraint")
limit.MaxSize = Vector2.new(560, 60)
limit.MinSize = Vector2.new(240, 36)
limit.Parent = chip

local seen: { [string]: boolean } = {}
local queue: { string } = {}
local showing = false
local momSays: { [string]: string } = {} -- chip text -> Mom's line to speak when it shows (Config.MOM.Calls)

local function pump()
	if showing then
		return
	end
	local text = table.remove(queue, 1)
	if not text then
		return
	end
	showing = true
	chip.Text = text
	local line = momSays[text]
	if line then
		Voice.Say("Mom", line, { priority = 2, maxWait = 4 })
	end
	chip.Visible = player:GetAttribute("InCutscene") == nil
	local scale = chip:FindFirstChildOfClass("UIScale") or Instance.new("UIScale")
	scale.Parent = chip
	scale.Scale = 0.6
	TweenService:Create(scale, TweenInfo.new(0.25, Enum.EasingStyle.Back), { Scale = 1 }):Play()
	task.delay(T.Seconds, function()
		chip.Visible = false
		showing = false
		task.wait(0.4)
		pump()
	end)
end

-- Shows `text` once (per `id`).
local function tip(id: string, text: string?)
	if not text or seen[id] then
		return
	end
	seen[id] = true
	local mom = Config.MOM.Calls[id] -- Mom's radio call: the same "why" in her voice (docs/story.md "Mom's story")
	if mom then
		text = "📻 Mom: " .. Voice.Fill(mom)
		momSays[text] = mom
	end
	table.insert(queue, text)
	pump()
end

player:GetAttributeChangedSignal("InCutscene"):Connect(function()
	if player:GetAttribute("InCutscene") ~= nil then
		chip.Visible = false
	elseif showing then
		chip.Visible = true
	end
end)

local function onRun(): boolean
	return player:GetAttribute("InLobby") ~= true
end

-- Snack crate arrow + hungry / thirsty ------------------------------------------------------------------------------

local function myCrate(): BasePart?
	for _, c in CollectionService:GetTagged("SnackCrate") do
		if c:IsA("BasePart") and c:GetAttribute("OwnerId") == player.UserId and c:IsDescendantOf(workspace) then
			return c
		end
	end
	return nil
end

local function syncCrate()
	local crate = myCrate()
	if crate then
		EdgeWarn.Show("SnackCrate", {
			guide = true, icon = "🍎", color = Color3.fromRGB(255, 190, 70), near = 6, word = "Eat!",
			at = function(): Vector3?
				return if crate.Parent then crate.Position else nil
			end,
		})
		tip("Crate", "🍎💧 Snack crate! Tap it on your raft")
	else
		EdgeWarn.Hide("SnackCrate")
	end
end
CollectionService:GetInstanceAddedSignal("SnackCrate"):Connect(syncCrate)
CollectionService:GetInstanceRemovedSignal("SnackCrate"):Connect(syncCrate)

local function meters()
	if not onRun() then
		return
	end
	local h = player:GetAttribute("Hunger")
	local w = player:GetAttribute("Thirst")
	if typeof(h) == "number" and h < Config.MAX_HUNGER * 0.5 then
		tip("Hungry", "🍗 Hungry! Eat food or a snack crate")
	end
	if typeof(w) == "number" and w < Config.MAX_THIRST * 0.5 then
		tip("Thirsty", "💧 Thirsty! Grab floating water bottles")
	end
end
player:GetAttributeChangedSignal("Hunger"):Connect(meters)
player:GetAttributeChangedSignal("Thirst"):Connect(meters)

-- First night, first planks, starter-job whys --------------------------------------------------------------------

workspace:GetAttributeChangedSignal("IsNight"):Connect(function()
	if workspace:GetAttribute("IsNight") == true and onRun() then
		tip("Night", "🌙 Night! Stay by the fire 🔥")
	end
end)

player.AttributeChanged:Connect(function(name: string)
	if name == "Item_Plank" then
		local n = player:GetAttribute(name)
		if typeof(n) == "number" and n > 0 and onRun() then
			tip("Planks", "🌲 Planks! Build and craft at the bench 🔨")
		end
	elseif name == "ObjectiveStep" then
		local step = player:GetAttribute(name)
		if typeof(step) == "number" and step > 0 then
			tip("Why" .. step, Config.OBJECTIVE_WHY[step])
		end
	end
end)

-- Danger whys (the first time each edge warning shows) ---------------------------------------------------------------

EdgeWarn.Shown:Connect(function(id: string)
	tip("Danger" .. id, Config.DANGER_WHY[id])
end)

-- Place whys (the first time you find each place) --------------------------------------------------------------------

task.spawn(function()
	local remotes = ReplicatedStorage:WaitForChild("Remotes")
	local discovery = remotes:WaitForChild("Discovery", 30)
	if discovery and discovery:IsA("RemoteEvent") then
		discovery.OnClientEvent:Connect(function(kind: any, data: any)
			if kind == "Found" and typeof(data) == "table" and data.Mine == true and typeof(data.Title) == "string" then
				tip("Place" .. data.Title, Config.PLACE_WHY[data.Title])
			end
		end)
	end
end)

-- In the water, home arrow, first rescue arrow (checked twice a second) ---------------------------------------------

local function crewRaft(): Model?
	local rafts = workspace:FindFirstChild("Rafts")
	if not rafts then
		return nil
	end
	local leaderId = player:GetAttribute("CrewLeaderId")
	local raft = (if typeof(leaderId) == "number" then rafts:FindFirstChild(`Raft_{leaderId}`) else nil)
		or rafts:FindFirstChild(`Raft_{player.UserId}`)
	return if raft and raft:IsA("Model") then raft else nil
end

local function home(): Vector3?
	local raft = crewRaft()
	if not raft then
		return nil
	end
	local x, y, z = raft:GetAttribute("OriginX"), raft:GetAttribute("OriginY"), raft:GetAttribute("OriginZ")
	if typeof(x) ~= "number" or typeof(y) ~= "number" or typeof(z) ~= "number" then
		return nil
	end
	return Vector3.new(x, y + 2, z)
end

local function firstCamp(near: Vector3): Model?
	local camps = workspace:FindFirstChild("Camps")
	if not camps then
		return nil
	end
	for _, camp in camps:GetChildren() do
		if camp:IsA("Model") and camp:GetAttribute("First") == true and camp:GetAttribute("Crew") == nil then
			local cf = camp:GetPivot()
			if (cf.Position - near).Magnitude < 200 then
				return camp
			end
		end
	end
	return nil
end

local homeShown, campShown = false, false
task.spawn(function()
	while true do
		task.wait(0.5)
		local hum = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
		local at = home()
		local running = onRun() and hum ~= nil and root ~= nil and at ~= nil
		if running and hum and hum:GetState() == Enum.HumanoidStateType.Swimming then
			tip("Swim", "🏊 Swim back to your raft!")
		end
		-- home: far away and not on screen
		local wantHome = false
		if running and root and at then
			local cam = workspace.CurrentCamera
			local onScreen = false
			if cam then
				local _, vis = cam:WorldToViewportPoint(at)
				onScreen = vis
			end
			wantHome = (root.Position - at).Magnitude > T.HomeFar and not onScreen
		end
		if wantHome ~= homeShown then
			homeShown = wantHome
			if wantHome then
				EdgeWarn.Show("Home", { guide = true, draw = HomeIcon.Draw, color = Color3.fromRGB(255, 160, 60), at = home })
			else
				EdgeWarn.Hide("Home")
			end
		end
		-- first rescue: days 1-3, until someone frees the helper
		local day = player:GetAttribute("RunDay")
		local camp = if running and at and typeof(day) == "number" and day <= 3 then firstCamp(at) else nil
		if (camp ~= nil) ~= campShown then
			campShown = camp ~= nil
			if camp then
				EdgeWarn.Show("FirstRescue", {
					guide = true, icon = "🙋", color = Color3.fromRGB(255, 225, 90), near = 14, word = "Help!",
					at = function(): Vector3?
						return if camp.Parent and camp:GetAttribute("Crew") == nil then camp:GetPivot().Position + Vector3.new(0, 6, 0) else nil
					end,
				})
				tip("Rescue", "🙋 Someone needs help! Swim to them")
			else
				EdgeWarn.Hide("FirstRescue")
			end
		end
	end
end)

-- Why you went down ------------------------------------------------------------------------------------------------

local CAUSE = {
	Hunger = "🍗 Too hungry!",
	Thirst = "💧 Too thirsty!",
	Drown = "🫧 Out of air!",
}

local cause = Instance.new("TextLabel")
cause.Name = "DownCause"
cause.AnchorPoint = Vector2.new(0.5, 0.5)
cause.Position = UDim2.new(0.5, 0, 0.2, 40) -- just under the Downed title (smaller: boss 2026-12-13 "ui is too big when down")
cause.Size = UDim2.fromOffset(300, 30)
cause.BackgroundTransparency = 1
cause.TextColor3 = Color3.fromRGB(255, 235, 200)
cause.TextStrokeTransparency = 0.2
cause.Font = Enum.Font.FredokaOne
cause.TextScaled = true
cause.Visible = false
cause.Parent = gui

player:GetAttributeChangedSignal("Downed"):Connect(function()
	if player:GetAttribute("Downed") == nil then
		cause.Visible = false
		return
	end
	local by = player:GetAttribute("HurtBy")
	local at = player:GetAttribute("HurtAt")
	local recent = typeof(at) == "number" and workspace:GetServerTimeNow() - at < 3
	cause.Text = if recent and typeof(by) == "string" and CAUSE[by] then CAUSE[by] else "⚔️ Hurt too much!"
	cause.Visible = true
	task.delay(6, function()
		cause.Visible = false
	end)
end)

syncCrate()
