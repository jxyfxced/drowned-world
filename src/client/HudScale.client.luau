--!strict
-- Phone-sized HUD (brother A 2026-12-10: "improve mobile hud, things are too big, needs to be clear but not too small
-- and just look better"). The HUD was laid out for a 720-high screen; a phone held sideways is about 360-430 high,
-- so every corner piece took a big bite of the view. On short screens each top-level piece of the HUD ScreenGuis
-- below gets a UIScale (it shrinks round its own anchor, so corner things stay in their corner). Panels that open
-- (craft, bag, shop...) fit themselves already (UiTheme.Skin) and are left alone. Display only.
local Players = game:GetService("Players")

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")

-- Only always-on HUD pieces: counters, bars, buttons, the tool bar, cards, banners.
local HUD: { [string]: boolean } = {
	HudLayout = true, Toolbar = true, SurvivalHUD = true, ObjectiveCard = true, Compass = true, HUD = true,
	MobileHud = true, Radar = true, RunGoals = true, IntroGoals = true, DiveHint = true, Shop = true, BoatGauge = true,
	SubControlsHud = true, RandomEvent = true, DiscoveryFeed = true, SaveNotice = true, RareFind = true, Carry = true, Hook = true, BossBar = true,
}
local SKIP: { [string]: boolean } = { Panel = true } -- the shop's own panel fits itself

-- Phone layout pass (brother A 2026-12-12: "too big, overlapping and crowded"): pieces you only read (cards, bars,
-- counters) shrink further on a short screen than the ones you tap (tool bar, action buttons stay thumb-sized).
local UI = (require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Config")) :: any).UI_PHONE
local TAPPED: { [string]: boolean } = { Toolbar = true, MobileHud = true, HudLayout = true, Carry = true, Hook = true, SubControlsHud = true }

local function factor(guiName: string?): number
	local camera = workspace.CurrentCamera
	local view = if camera then camera.ViewportSize else Vector2.new(1280, 720)
	-- Keep HUD comfortable and compact across phones, laptops, and desktop viewports so nothing crowds or overlaps.
	if guiName and TAPPED[guiName] then
		return math.clamp(view.Y / 740, UI.ButtonScaleMin, 0.94)
	end
	return math.clamp(view.Y / 820, UI.InfoScaleMin, 0.90)
end

local scales: { UIScale } = {}

local function scaleOf(obj: Instance)
	if not obj:IsA("GuiObject") or SKIP[obj.Name] or obj:FindFirstChildOfClass("UIScale") then
		return
	end
	if obj.Size.X.Scale >= 0.9 and obj.Size.Y.Scale >= 0.9 then
		return -- a full-screen layer (flash, vignette): never shrink it
	end
	local s = Instance.new("UIScale")
	s.Name = "HudScale"
	s.Scale = factor(obj.Parent and obj.Parent.Name)
	s.Parent = obj
	table.insert(scales, s)
end

local function watch(gui: Instance)
	if not gui:IsA("ScreenGui") or not HUD[gui.Name] then
		return
	end
	for _, c in gui:GetChildren() do
		scaleOf(c)
	end
	gui.ChildAdded:Connect(function(c)
		task.defer(scaleOf, c)
	end)
end

for _, g in playerGui:GetChildren() do
	watch(g)
end
playerGui.ChildAdded:Connect(function(g)
	task.defer(watch, g)
end)

local function refresh()
	for i = #scales, 1, -1 do
		local s = scales[i]
		if s.Parent then
			local owner = s.Parent.Parent
			s.Scale = factor(owner and owner.Name)
		else
			table.remove(scales, i)
		end
	end
end
local camConn: RBXScriptConnection? = nil
local function hookCamera()
	if camConn then
		camConn:Disconnect()
		camConn = nil
	end
	local camera = workspace.CurrentCamera
	if camera then
		camConn = camera:GetPropertyChangedSignal("ViewportSize"):Connect(refresh)
		refresh()
	end
end
hookCamera()
workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(hookCamera)
