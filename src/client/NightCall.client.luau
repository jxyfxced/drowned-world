--!strict
-- The first-night call (A-AI 2026-12-10, segment "first night": at dusk nothing told a new player what to do, and the
-- starting fire dies right about then). Display only; reads replicated attributes, sends nothing.
-- * ~Config.NIGHT_CALL.WarnSeconds before dark (once per day): a banner "Night is coming!" (+ "Feed the fire!" when the
--   crew fire won't last) and a horn.
-- * When night starts: "Stay by the fire!" for a moment.
-- * While night is near or here and the fire is low/out: a big bouncing 🔥 "Add wood" arrow over your raft's campfire,
--   so a kid sees where to go. The campfire's own "Add wood" prompt does the rest (server, SupplyBenchService).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local Audio = require(script.Parent:WaitForChild("Audio"))

local player = Players.LocalPlayer
local rafts = workspace:WaitForChild("Rafts")
local C = Config.NIGHT_CALL

local gui = Instance.new("ScreenGui")
gui.Name = "NightCall"
gui.ResetOnSpawn = false
gui.Parent = player:WaitForChild("PlayerGui")
local banner = Instance.new("TextLabel")
banner.AnchorPoint = Vector2.new(0.5, 0)
banner.Position = UDim2.new(0.5, 0, 0, 160)
banner.Size = UDim2.fromOffset(380, 46)
banner.BackgroundColor3 = Color3.fromRGB(40, 30, 90)
banner.BackgroundTransparency = 0.1
banner.TextColor3 = Color3.new(1, 1, 1)
banner.Font = Enum.Font.FredokaOne
banner.TextScaled = true
banner.Visible = false
banner.Parent = gui
Instance.new("UICorner", banner).CornerRadius = UDim.new(0.3, 0)
local stroke = Instance.new("UIStroke")
stroke.Thickness = 3
stroke.Color = Color3.fromRGB(15, 10, 40)
stroke.Parent = banner
local pad = Instance.new("UIPadding")
pad.PaddingLeft = UDim.new(0, 12)
pad.PaddingRight = UDim.new(0, 12)
pad.PaddingTop = UDim.new(0, 4)
pad.PaddingBottom = UDim.new(0, 4)
pad.Parent = banner

local bannerToken = 0
local function say(text: string, seconds: number, color: Color3?)
	bannerToken += 1
	local mine = bannerToken
	banner.Text = text
	banner.BackgroundColor3 = color or Color3.fromRGB(40, 30, 90)
	banner.Visible = true
	banner.Size = UDim2.fromOffset(300, 36)
	TweenService:Create(banner, TweenInfo.new(0.3, Enum.EasingStyle.Back), { Size = UDim2.fromOffset(380, 46) }):Play()
	task.delay(seconds, function()
		if bannerToken == mine then
			banner.Visible = false
		end
	end)
end

local function myRaft(): Model?
	local leaderId = player:GetAttribute("CrewLeaderId")
	local raft = (if typeof(leaderId) == "number" then rafts:FindFirstChild(`Raft_{leaderId}`) else nil)
		or rafts:FindFirstChild(`Raft_{player.UserId}`)
	if raft and raft:IsA("Model") then
		return raft
	end
	return nil
end

local function hearthOf(raft: Model): BasePart?
	for _, child in raft:GetChildren() do
		if child:IsA("BasePart") and child:GetAttribute("PieceType") == "Hearth" then
			return child
		end
	end
	return nil
end

-- The arrow over the campfire (a local billboard on the hearth piece).
local arrow: BillboardGui? = nil
local function setArrow(hearth: BasePart?, on: boolean, out: boolean)
	if not on or not hearth then
		if arrow then
			arrow:Destroy()
			arrow = nil
		end
		return
	end
	if arrow and arrow.Parent ~= hearth then
		arrow:Destroy()
		arrow = nil
	end
	if not arrow then
		local bb = Instance.new("BillboardGui")
		bb.Name = "FeedFireArrow"
		bb.Size = UDim2.fromOffset(120, 110)
		bb.StudsOffsetWorldSpace = Vector3.new(0, 11, 0)
		bb.AlwaysOnTop = true
		bb.MaxDistance = 200
		bb.LightInfluence = 0
		local icon = Instance.new("TextLabel")
		icon.Name = "Icon"
		icon.Size = UDim2.fromScale(1, 0.62)
		icon.BackgroundTransparency = 1
		icon.TextScaled = true
		icon.Text = "🔥⬇"
		icon.Parent = bb
		local label = Instance.new("TextLabel")
		label.Name = "Label"
		label.Position = UDim2.fromScale(0, 0.62)
		label.Size = UDim2.fromScale(1, 0.38)
		label.BackgroundTransparency = 1
		label.Font = Enum.Font.FredokaOne
		label.TextScaled = true
		label.TextColor3 = Color3.fromRGB(255, 210, 90)
		label.TextStrokeTransparency = 0
		label.Parent = bb
		bb.Parent = hearth
		arrow = bb
	end
	local label = (arrow :: BillboardGui):FindFirstChild("Label") :: TextLabel
	label.Text = if out then "Fire's out! Add wood" else "Add wood"
end

local calledDay: number? = nil
local wasNight = workspace:GetAttribute("IsNight") == true
local acc = 0
RunService.Heartbeat:Connect(function(dt)
	-- bob the arrow every frame
	if arrow then
		arrow.StudsOffsetWorldSpace = Vector3.new(0, 11 + math.sin(os.clock() * 5) * 0.8, 0)
	end
	acc += dt
	if acc < 0.5 then
		return
	end
	acc = 0
	local playing = player:GetAttribute("InLobby") == false and player:GetAttribute("InCutscene") == nil
	local raft = if playing then myRaft() else nil
	local hearth = raft and hearthOf(raft)
	local isNight = workspace:GetAttribute("IsNight") == true
	local progress = workspace:GetAttribute("CycleProgress")
	local cycle = Config.DAY_SECONDS + Config.NIGHT_SECONDS
	local toNight = if not isNight and typeof(progress) == "number" then Config.DAY_SECONDS - progress * cycle else math.huge
	local fuel = raft and raft:GetAttribute("FireFuel")
	fuel = if typeof(fuel) == "number" then fuel else nil
	-- fuel the fire needs to burn until dawn from now
	local burn = Config.FIRE_BURN_PER_SECOND
	local need = if isNight
		then (1 - (typeof(progress) == "number" and progress or 1)) * cycle * burn * Config.FIRE_NIGHT_BURN_MULT
		else math.max(0, toNight) * burn + Config.NIGHT_SECONDS * burn * Config.FIRE_NIGHT_BURN_MULT
	-- short: won't last till dawn (dusk banner says "Feed the fire"); low: also goes out within SoonSeconds (arrow)
	local short = fuel ~= nil and fuel < need * C.LowShare
	-- (the arrow only shows near or at night, so measure "soon" at the night burn rate)
	local low = short and fuel ~= nil and fuel <= burn * Config.FIRE_NIGHT_BURN_MULT * C.SoonSeconds
	local out = fuel ~= nil and fuel <= 0

	if playing and raft then
		local day = workspace:GetAttribute("ServerDay")
		if toNight <= C.WarnSeconds and toNight > 0 and calledDay ~= day then
			calledDay = if typeof(day) == "number" then day else -1
			say(if short then "🌙 Night is coming! Feed the fire 🔥" else "🌙 Night is coming! Stay near the fire", C.BannerSeconds)
			Audio.Play("Horn", nil, 0.8)
		end
		if isNight and not wasNight then
			say(if out then "🔥 Fire's out! Add wood!" else "🔥 Stay by the fire!", C.BannerSeconds, Color3.fromRGB(120, 40, 20))
		end
	end
	wasNight = isNight
	local nightNear = isNight or toNight <= C.ArrowSeconds
	setArrow(hearth, playing and nightNear and (low or out), out)
end)
