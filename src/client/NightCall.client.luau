--!strict
-- The first-night call (A-AI 2026-12-10, segment "first night": at dusk nothing told a new player what to do, and the
-- starting fire dies right about then). Display only; reads replicated attributes, sends nothing.
-- * ~Config.NIGHT_CALL.WarnSeconds before dark (once per day): a horn, a glowing moon at the top edge with a dusk-blue
--   edge pulse, and a fire cue pointing to your campfire (EdgeWarn; brother A 2026-12-11: no text banners mid-screen).
-- * When night starts: the fire cue again for a moment (an orange pulse too if the fire is out).
-- * While night is near or here and the fire is low/out: a big bouncing 🔥 "Add wood" arrow over your raft's campfire,
--   so a kid sees where to go. The campfire's own "Add wood" prompt does the rest (server, SupplyBenchService).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local Audio = require(script.Parent:WaitForChild("Audio"))
local EdgeWarn = require(script.Parent:WaitForChild("EdgeWarn"))

local player = Players.LocalPlayer
local rafts = workspace:WaitForChild("Rafts")
local C = Config.NIGHT_CALL

local DUSK = Color3.fromRGB(70, 60, 200)
local FIRE = Color3.fromRGB(255, 150, 50)

-- The fire cue: points the way to the campfire; gone once you are next to it (its "Add wood" arrow takes over).
local function fireCue(hearth: BasePart?, seconds: number, word: string?)
	if not hearth then
		return
	end
	local h: BasePart = hearth
	EdgeWarn.Show("NightFire", {
		guide = true,
		icon = "🔥",
		word = word,
		color = FIRE,
		near = 18,
		seconds = seconds,
		at = function(): Vector3?
			return if h.Parent then h.Position else nil
		end,
	})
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
	local label = (arrow :: BillboardGui):FindFirstChild("Label")
	if label and label:IsA("TextLabel") then
		label.Text = if out then "Fire's out! Add wood" else "Add wood"
	end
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
		local dayKey = if typeof(day) == "number" then day else 0
		if toNight <= C.WarnSeconds and toNight > 0 and calledDay ~= dayKey then
			calledDay = dayKey
			EdgeWarn.Show("NightCall", {
				icon = "🌙",
				word = "Night falling!",
				color = DUSK,
				pulse = DUSK,
				seconds = C.BannerSeconds,
			})
			fireCue(hearth, C.BannerSeconds + 4, if out then "Light the fire!" else "Back to light")
			Audio.Play("Horn", nil, 0.8)
		end
		if isNight and not wasNight then
			EdgeWarn.Show("NightFall", {
				icon = "👁️",
				word = if out then "Fire is out!" else "Stay in light!",
				color = if out then FIRE else DUSK,
				pulse = if out then FIRE else DUSK,
				seconds = C.BannerSeconds,
			})
			fireCue(hearth, C.BannerSeconds + 2, if out then "Add wood!" else "Safe light")
			if out then
				Audio.Play("Horn", nil, 0.62)
			end
		end
	end
	wasNight = isNight
	local nightNear = isNight or toNight <= C.ArrowSeconds
	setArrow(hearth, playing and nightNear and (low or out), out)
end)
