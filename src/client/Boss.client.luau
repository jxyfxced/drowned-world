--!strict
-- Boss fight HUD + hitting weak spots (BossService). The client only shows state and asks; the server checks
-- the fight, range, cooldown and that the weak spot is open, and does the damage.
-- Top bar: boss name + one pip per weak spot (landmark attributes BossName / FusesLeft / FusesTotal).
-- V (or the mobile "Hit" button through HudBus action "BossHit") hits the nearest open weak spot in range.
-- TODO(brother): boss bar art, hit sound / spark on the fuse box, mobile button art (see docs/art-needed.md).

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local HudBus = require(script.Parent:WaitForChild("HudBus"))
local requestEvent = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("BossRequest") :: RemoteEvent

local player = Players.LocalPlayer
local setPieces = workspace:WaitForChild("SetPieces")

local gui = Instance.new("ScreenGui")
gui.Name = "Boss"
gui.ResetOnSpawn = false
gui.Parent = player:WaitForChild("PlayerGui")

local bar = Instance.new("Frame")
bar.AnchorPoint = Vector2.new(0.5, 0)
bar.Position = UDim2.new(0.5, 0, 0, 150) -- under the day banner and compass (top-centre)
bar.Size = UDim2.fromOffset(320, 54)
bar.BackgroundColor3 = Color3.fromRGB(20, 14, 12)
bar.BackgroundTransparency = 0.25
bar.Visible = false
bar.Parent = gui
local corner = Instance.new("UICorner")
corner.CornerRadius = UDim.new(0, 8)
corner.Parent = bar

local title = Instance.new("TextLabel")
title.BackgroundTransparency = 1
title.Position = UDim2.fromOffset(0, 4)
title.Size = UDim2.new(1, 0, 0, 22)
title.Font = Enum.Font.GothamBlack
title.TextScaled = true
title.TextColor3 = Color3.fromRGB(255, 210, 120)
title.Parent = bar

local pips = Instance.new("TextLabel")
pips.BackgroundTransparency = 1
pips.Position = UDim2.fromOffset(0, 28)
pips.Size = UDim2.new(1, 0, 0, 20)
pips.Font = Enum.Font.GothamBold
pips.TextScaled = true
pips.TextColor3 = Color3.fromRGB(255, 240, 200)
pips.Parent = bar

-- Above the mimic hint (-224) and its toast (-257).
local hint = Instance.new("TextLabel")
hint.AnchorPoint = Vector2.new(0.5, 1)
hint.Position = UDim2.new(0.5, 0, 1, -290)
hint.Size = UDim2.fromOffset(280, 28)
hint.BackgroundTransparency = 0.3
hint.BackgroundColor3 = Color3.fromRGB(60, 40, 0)
hint.TextColor3 = Color3.fromRGB(255, 235, 140)
hint.Font = Enum.Font.GothamBold
hint.TextScaled = true
hint.Text = if HudBus.IsTouch() then "Hit: break the fuse box!" else "V: break the fuse box!"
hint.Visible = false
hint.Parent = gui

local toast = hint:Clone()
toast.Position = UDim2.new(0.5, 0, 1, -322)
toast.BackgroundColor3 = Color3.fromRGB(30, 20, 10)
toast.Parent = gui

local toastToken = 0
local function showToast(text: string, seconds: number?)
	toastToken += 1
	local mine = toastToken
	toast.Text = text
	toast.Visible = true
	task.delay(seconds or 1.4, function()
		if toastToken == mine then
			toast.Visible = false
		end
	end)
end

local function rootPart(): BasePart?
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	return if root and root:IsA("BasePart") then root else nil
end

-- The boss landmark closest to me (only my crew's fight is ever near my raft).
local function myLandmark(): Model?
	local root = rootPart()
	if not root then
		return nil
	end
	local best: Model? = nil
	local bestDist = Config.BOSS_LEASH + 100
	for _, child in setPieces:GetChildren() do
		if child:IsA("Model") and child:GetAttribute("BossName") ~= nil then
			local d = (child:GetPivot().Position - root.Position).Magnitude
			if d < bestDist then
				best, bestDist = child, d
			end
		end
	end
	return best
end

local function nearestOpenSpot(landmark: Model?): BasePart?
	local root = rootPart()
	if not root or not landmark then
		return nil
	end
	local best: BasePart? = nil
	local bestDist = Config.BOSS_HIT_RANGE
	for _, d in landmark:GetDescendants() do
		if d:IsA("BasePart") and d:GetAttribute("Open") == true and CollectionService:HasTag(d, "BossWeakSpot") then
			local dist = (d.Position - root.Position).Magnitude
			if dist <= bestDist then
				best, bestDist = d, dist
			end
		end
	end
	return best
end

local current: Model? = nil
RunService.RenderStepped:Connect(function()
	local landmark = myLandmark()
	current = landmark
	local fighting = landmark ~= nil and landmark:GetAttribute("BossState") == "Fight"
	bar.Visible = false -- name + health now in BossBar.client.luau (one bar for every boss)
	if landmark and fighting then
		title.Text = string.upper(tostring(landmark:GetAttribute("BossName")))
		local total = (landmark:GetAttribute("FusesTotal") :: number?) or 0
		local left = (landmark:GetAttribute("FusesLeft") :: number?) or 0
		pips.Text = `Fuse boxes  {string.rep("● ", left)}{string.rep("○ ", total - left)}`
	end
	local spot = if fighting then nearestOpenSpot(landmark) else nil
	hint.Visible = spot ~= nil
	if spot then
		-- What to hit, in kid words: the Scoreboard's fuse box, Iggy Rex's throat, or his tongue holding a crewmate.
		local what = if spot:GetAttribute("Tongue") == true then "hit the tongue!"
			elseif string.sub(spot.Name, 1, 6) == "Throat" then "hit the glowing throat!"
			else "break the fuse box!"
		hint.Text = if HudBus.IsTouch() then `Hit: {what}` else `V: {what}`
	end
end)

local function tryHit(): boolean
	local spot = nearestOpenSpot(current)
	if spot then
		require(script.Parent:WaitForChild("ActionAnims")).Swing()
		requestEvent:FireServer("Hit", spot)
		return true
	end
	return false
end

UserInputService.InputBegan:Connect(function(input: InputObject, processed: boolean)
	if processed or input.KeyCode ~= Enum.KeyCode.V then
		return
	end
	tryHit()
end)

-- MobileHud's "Hit" button calls this when no mimic is in range.
HudBus.RegisterAction("BossHit", function(down: boolean)
	if down then
		tryHit()
	end
end)

local REASONS: { [string]: string } = {
	["too far"] = "Get closer!",
	["closed"] = "Wait until it glows",
	["dead"] = "You can't fight now",
}

requestEvent.OnClientEvent:Connect(function(action: string, a: any, b: any)
	if action == "Hit" then
		local ok: boolean, reason: string = a, b
		if ok and reason == "broken" then
			showToast("Fuse box broken!")
		elseif not ok and REASONS[reason] then
			showToast(REASONS[reason])
		end
	elseif action == "End" then
		local won: boolean = b
		if won then
			local def = (Config.BOSSES :: any)[a]
			showToast(`{if def then def.Name else "The boss"} is beaten! Loot is in your bag.`, 4)
		else
			showToast(`Your crew went down. The boss comes back in {Config.BOSS_RETRY_SECONDS} s.`, 4)
		end
	end
end)
