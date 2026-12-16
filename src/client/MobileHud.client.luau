--!strict
-- HUD mobile buttons (design.md §8 "Mobile"). Shown only on touch devices (HudBus.IsTouch()).
--   Simpler phone controls (A-AI 2026-12-09, brother A: "more simple, less clutter, even deleting things"):
--   ONE big action button left of Roblox's jump button that becomes whatever fits right now: ⚔️ Hit (weapon in hand
--   or an enemy close), 🎣 Fish (rod in hand; Reel / HOOK! / Hold while fishing), ⚓ Hook (hook in hand). Small Run
--   and Gull (when you have a pet) buttons sit above it. While holding a piece the arc becomes Place / Remove /
--   Repair / Done; tap the deck first to pick the cell (RaftBuild.client.luau).
--   Menu: one 📋 button at the top-left opens big icon buttons for Bag, Craft, Fish book, Ship's log, Bottle, Crew
--   (replaces the left column, which HudLayout hides on touch).
-- Buttons call the same code paths as the keys (HudBus actions / toggles), so every request still goes through
-- the same RemoteEvents and the server checks it. Nothing new on the server.
-- Test on PC: set Player attribute ForceMobileHud = true on the client.
-- TODO(brother): real icons for the buttons (docs/art-needed.md); try it on a real phone.

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local HudBus = require(script.Parent:WaitForChild("HudBus"))
local Icons = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Icons"))
local mimicEvent = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("MimicRequest") :: RemoteEvent

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")
local camera = workspace.CurrentCamera
local mimicsFolder = workspace:WaitForChild("Mimics")

local DARK = Color3.fromRGB(25, 25, 31)
local LIGHT = Color3.fromRGB(235, 245, 255)
local GOLD = Color3.fromRGB(255, 210, 90)

local gui = Instance.new("ScreenGui")
gui.Name = "MobileHud"
gui.ResetOnSpawn = false
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
gui.DisplayOrder = 3 -- above Toolbar (2), strictly below modals/panels (>= 4)
gui.IgnoreGuiInset = true -- screen pixels, like the fallback jump spot below; matched to the TouchGui when it exists
gui.Enabled = false
gui.Parent = playerGui

local function corner(parent: Instance, radius: UDim)
	-- Reuse the one UiTheme made (a second UICorner is ignored: the buttons stayed square-ish, brother A 2026-12-10
	-- "instead of the rectangle hud buttons, give circle buttons").
	local c = parent:FindFirstChildOfClass("UICorner") or Instance.new("UICorner")
	c.CornerRadius = radius
	c.Parent = parent
end

-- Action buttons ------------------------------------------------------------------------------------

type Action = { Name: string, Text: string, Action: string?, Toggle: string? }

-- "Main" has no fixed action: mainAction() picks it at the moment you press.
local NORMAL: { Action } = {
	{ Name = "Main", Text = "" },
	-- A loose thing in reach while a tool has the big button: grab it with this one (mainAction below).
	{ Name = "Grab", Text = "✊\nGrab", Action = "Grab" },
	{ Name = "Run", Text = "🏃\nSprint", Action = "Sprint" }, -- tap: run on / off; tap twice fast: dodge roll (Sprint.client.luau)
	{ Name = "Gull", Text = "🐦\nGull", Action = "Pet" }, -- no Build button: hold a piece stack in the tool bar (Toolbar.client.luau)
	-- Driving a boat with a boost (HudBus state "BoatBoost", BoatHud.client.luau): this takes the main button's spot
	{ Name = "Boost", Text = "🔥", Action = "BoatBoost" },
	-- In a boat (HudBus state "BoatSeats", Boat.client.luau): move to the next free seat. On the small arc above jump,
	-- clear of the 🔥 button and the speed gauge.
	{ Name = "Seat", Text = "🪑\n↔️", Action = "BoatSeat" },
	-- Swimming (HudBus state "Swimming", Dive.client): hold to dive down. Big in the main spot when that is free,
	-- else on the small arc. Comes after Main: it needs to know whether Main is shown.
	{ Name = "Dive", Text = "🤿", Action = "Dive" },
	-- (No round 💨 Dodge button any more, brother A 2026-12-12: the roll is 🏃 tapped twice fast. The bar on 🏃's side
	-- shows how far a roll goes (food + water, HudBus "DodgePower"); a dark disc covers 🏃 while the roll recharges.)
	-- Under water (HudBus state "SwimDeep", Dive.client + Swim.client): 💨 burst kick / dodge on the small arc, and
	-- small ⬆ ⬇ (hold) in a column left of the big button's spot, clear of every other button. The 🤿 is surface only.
	{ Name = "Kick", Text = "💨", Action = "SwimKick" },
	{ Name = "SwimUp", Text = "⬆", Action = "SwimUp" },
	{ Name = "SwimDown", Text = "⬇", Action = "SwimDown" },
}
local BUILDING: { Action } = {
	{ Name = "Place", Text = "Place", Action = "BuildPlace" },
	{ Name = "Remove", Text = "Remove", Action = "BuildRemove" },
	{ Name = "Repair", Text = "Repair", Action = "BuildRepair" },
	{ Name = "Done", Text = "Done", Toggle = "Build" },
}

local FISH_TEXT: { [string]: string } = { Idle = "🎣\nFish", Waiting = "🎣\nReel", Bite = "❗\nHOOK!", Reeling = "🎣\nHold" }
local MAIN_TEXT: { [string]: string } = { Eat = "🍽\nEat", Chop = "🪓\nChop", Hit = "⚔️\nHit", Hook = "🥅\nThrow", Drop = "✋\nDrop", Grab = "✊\nGrab", Shoot = "💥\nShoot" }
local MAIN_SCALE = 1.45 -- the main button is this much bigger than the small ones

-- Is an enemy close enough that the main button should be Hit?
local function enemyNear(): boolean
	if HudBus.GetState("IguanaNear") == true or HudBus.GetState("DogNear") == true or HudBus.GetState("BirdNear") == true
		or HudBus.GetState("HunterNear") == true or HudBus.GetState("GatorNear") == true or HudBus.GetState("MutantNear") == true or HudBus.GetState("AlienNear") == true then
		return true
	end
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not root or not root:IsA("BasePart") then
		return false
	end
	for _, boss in game:GetService("CollectionService"):GetTagged("BossBar") do
		if boss:IsA("Model") and boss:GetAttribute("BossActive") == true
			and (boss:GetPivot().Position - root.Position).Magnitude < 150 then
			return true -- a boss fight is on next to you: hit its weak spot / valve
		end
	end
	for _, child in mimicsFolder:GetChildren() do
		if child:IsA("Model") and child.PrimaryPart
			and (child.PrimaryPart.Position - root.Position).Magnitude <= Config.MIMIC_HIT_RANGE * 2 then
			return true
		end
	end
	return false
end

-- What the main button does right now (nil = nothing to do, button hidden).
local function mainAction(): string?
	local fishing = (HudBus.GetState("FishState") or "Idle") ~= "Idle"
	local tool = HudBus.GetState("Tool")
	-- An enemy close and no weapon out: the weapon slot glows red (Toolbar) so you know what to pick.
	local danger = tool ~= "Weapon" and tool ~= "Gun" and enemyNear()
	if HudBus.GetState("EnemyNear") ~= danger then
		HudBus.SetState("EnemyNear", danger)
	end
	-- The tool in your hand wins over a loose thing nearby (brother A 2026-12-11: "the action button near grabbables
	-- blocks fishing"): with the rod, net, axe, knife or food out the big button does that, and a small ✊ Grab button
	-- shows on the arc above the jump button (layout below; B on a controller). Empty hands: the big button grabs.
	if player:GetAttribute("Carrying") ~= nil then
		return "Drop" -- holding something (a net catch, a gas can): the big button lets go (brother A 2026-12-10)
	elseif fishing then
		return "Fish" -- finish the cast you started
	elseif tool == "Weapon" then
		return "Hit" -- only with the weapon in your hand (brother A 2026-12-10)
	elseif tool == "Gun" then
		return "Shoot" -- a shooter in your hand (Gun.client; hold to keep shooting)
	elseif tool == "Axe" then
		return "Chop" -- Chop.client: the nearest palm / building in reach
	elseif tool == "Food" then
		return "Eat" -- Food.client: eat the food in your hand
	elseif tool == "Rod" then
		return "Fish"
	elseif tool == "Hook" then
		return "Hook"
	elseif HudBus.GetState("GrabNear") == true then
		return "Grab" -- a loose thing within reach (Carry.client): the big button picks it up (brother A 2026-12-10)
	end
	return nil
end

HudBus.SetMainPicker(mainAction)
-- "Main" for controllers (Gamepad.client's trigger): what the big button would do; release lets go of the same one.
local mainHeld: string? = nil
HudBus.RegisterAction("Main", function(down: boolean)
	if down then
		mainHeld = mainAction()
		if mainHeld then
			HudBus.Action(mainHeld, true)
		end
	elseif mainHeld then
		HudBus.Action(mainHeld, false)
		mainHeld = nil
	end
end)

local arc = Instance.new("Frame")
arc.Name = "Arc"
arc.Size = UDim2.fromScale(1, 1)
arc.BackgroundTransparency = 1
arc.Parent = gui

local buttons: { [string]: TextButton } = {}
local sizeConstraints: { [string]: UISizeConstraint } = {}
local held: { [InputObject]: string } = {} -- input → action name, to release a hold even if the finger slides off
local infoByName: { [string]: Action } = {}

local function releaseHeld()
	for input, action in held do
		held[input] = nil
		HudBus.Action(action, false)
	end
end

local function viewportScale(view: Vector2): number
	if view.X <= 560 then
		return 0.72
	elseif view.X <= 700 or view.Y <= 430 then
		return 0.82
	end
	return 1
end

local UiTheme = require(script.Parent:WaitForChild("UiTheme"))
local function makeButton(info: Action): TextButton
	local size = Config.MOBILE_HUD_BUTTON_SIZE
	local button = Instance.new("TextButton")
	button.Name = info.Name
	button.AnchorPoint = Vector2.new(0.5, 0.5)
	button.Size = UDim2.fromOffset(size, size)
	button.BackgroundColor3 = DARK
	button.BackgroundTransparency = 0.25
	button.Font = Enum.Font.GothamBold
	button.TextSize = 15
	button.TextColor3 = LIGHT
	button.Text = info.Text
	button.Visible = false
	button.Parent = arc
	local constraint = Instance.new("UISizeConstraint")
	constraint.MinSize = Vector2.new(38, 38)
	constraint.MaxSize = Vector2.new(size, size)
	constraint.Parent = button
	sizeConstraints[info.Name] = constraint
	-- Chunky glossy round buttons (UiTheme), like the hits' phone buttons.
	UiTheme.Chunky(button, "info")
	corner(button, UDim.new(0.5, 0))

	button.InputBegan:Connect(function(input: InputObject)
		if input.UserInputType ~= Enum.UserInputType.Touch and input.UserInputType ~= Enum.UserInputType.MouseButton1 then
			return
		end
		local action = if info.Name == "Main" then mainAction() else info.Action
		if info.Toggle then
			HudBus.Toggle(info.Toggle)
		elseif action then
			held[input] = action
			HudBus.Action(action, true)
		end
	end)
	infoByName[info.Name] = info
	return button
end

for _, info in NORMAL do
	buttons[info.Name] = makeButton(info)
end
for _, info in BUILDING do
	buttons[info.Name] = makeButton(info)
end

UserInputService.InputEnded:Connect(function(input: InputObject)
	local action = held[input]
	if action then
		held[input] = nil
		HudBus.Action(action, false)
	end
end)

-- "Hit": the same pick as V in Mimic.client.luau (nearest mimic in range); MimicService checks everything
-- and Mimic.client.luau shows the reply.
HudBus.RegisterAction("Hit", function(down: boolean)
	if not down then
		return
	end
	HudBus.SetState("Swing", os.clock()) -- Weapon.client.luau swings your weapon
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not root or not root:IsA("BasePart") then
		return
	end
	local best: Model? = nil
	local bestDist = Config.MIMIC_HIT_RANGE
	for _, child in mimicsFolder:GetChildren() do
		if child:IsA("Model") and child.PrimaryPart then
			local d = (child.PrimaryPart.Position - root.Position).Magnitude
			if d <= bestDist then
				best, bestDist = child, d
			end
		end
	end
	if best then
		require(script.Parent:WaitForChild("ActionAnims")).Swing()
		mimicEvent:FireServer("Hit", best, require(script.Parent:WaitForChild("AimPoint")).On(best))
	elseif HudBus.GetState("MutantNear") == true then
		HudBus.Action("MutantHit", true) -- a mutant in range (Mutant.client.luau)
	elseif HudBus.GetState("IguanaNear") == true then
		HudBus.Action("IguanaHit", true) -- an iguana in range (Iguana.client.luau)
	elseif HudBus.GetState("DogNear") == true then
		HudBus.Action("DogHit", true) -- a stray dog in range (Dog.client.luau)
	elseif HudBus.GetState("AlienNear") == true then
		HudBus.Action("AlienHit", true) -- the Deep Light's core dipped low (Alien.client.luau)
	elseif HudBus.GetState("HunterNear") == true then
		HudBus.Action("HunterHit", true) -- Glowjaw in reach (NightHunter.client.luau)
	elseif HudBus.GetState("GatorNear") == true then
		HudBus.Action("GatorHit", true) -- Canal alligator in reach (Hunter.client.luau)
	elseif HudBus.GetState("BirdNear") == true then
		HudBus.Action("BirdHit", true) -- a bird swooping low (Bird.client.luau)
	else
		HudBus.Action("BossHit", true) -- no mimic near: an open boss weak spot (Boss.client.luau)
		HudBus.Action("HoodHit", true) -- or Big Sal's glowing valve (HoodBoss.client.luau)
		HudBus.Action("BigLidHit", true) -- or Big Lid's keyhole / a bonk on the chest (BigLid.client.luau)
		HudBus.Action("FinHit", true) -- or Fin's glowing gill (Fin.client.luau)
		HudBus.Action("BigYellowHit", true) -- or Big Yellow's open back door / a clang on the bus (BigYellow.client.luau)
		HudBus.Action("TootHit", true) -- or Old Toot's glowing smokestack (OldToot.client.luau)
		HudBus.Action("UpdateBossHit", true) -- or an update boss's glowing weak spot (UpdateBosses.client.luau; held, off by default)
	end
end)

-- Where Roblox's jump button is (centre, size). Falls back to Roblox's default spots if it isn't there yet.
local function jumpButton(): (Vector2, number)
	local touchGui = playerGui:FindFirstChild("TouchGui")
	local frame = touchGui and touchGui:FindFirstChild("TouchControlFrame")
	local jump = frame and frame:FindFirstChild("JumpButton")
	if jump and jump:IsA("GuiObject") and jump.AbsoluteSize.X > 0 then
		return jump.AbsolutePosition + jump.AbsoluteSize / 2, jump.AbsoluteSize.X
	end
	local view = camera.ViewportSize
	local small = math.min(view.X, view.Y) <= 500
	local size = if small then 70 else 120
	local fromEdge = if small then Vector2.new(95, 90) else Vector2.new(170, 210)
	return Vector2.new(view.X - fromEdge.X + size / 2, view.Y - fromEdge.Y + size / 2), size
end

-- Visible buttons, spread evenly on an arc from left of jump (170°) to just right of straight up (290°).
local ARC_FROM, ARC_TO = 170, 290
local SMALL_FROM, SMALL_TO = 235, 285 -- Run / Gull: above the jump button, clear of the big main button

local function setBtnSize(name: string, px: number)
	local b = buttons[name]
	if b then
		b.Size = UDim2.fromOffset(px, px)
	end
	local c = sizeConstraints[name]
	if c then
		c.MinSize = Vector2.new(math.min(38, px), math.min(38, px))
		c.MaxSize = Vector2.new(px, px)
	end
end

local function layout()
	local building = HudBus.GetState("Building") == true
	local shown: { TextButton } = {}
	local list = if building then BUILDING else NORMAL
	for _, b in buttons do
		b.Visible = false
	end
	local view = camera.ViewportSize
	local scale = viewportScale(view)
	local centre, jumpSize = jumpButton()
	local size = math.clamp(math.round(Config.MOBILE_HUD_BUTTON_SIZE * scale), 44, Config.MOBILE_HUD_BUTTON_SIZE)
	local gap = math.clamp(math.round(Config.MOBILE_HUD_ARC_GAP * scale), 10, Config.MOBILE_HUD_ARC_GAP)
	local big = math.clamp(math.round(size * MAIN_SCALE), 58, 92)
	local smallTextSize = math.max(12, math.round(15 * scale))

	-- Safe-area bounds so buttons never overlap the minimap, bottom hotbar, left thumbstick, center screen, or jump button.
	local insetTop = if gui.IgnoreGuiInset then GuiService:GetGuiInset().Y else 0
	local minimapPx = if (Config :: any).MinimapPx then (Config :: any).MinimapPx(view.Y) :: number else 120
	local topSafeY = math.max(insetTop + 12, (Config.MINIMAP.Top or -40) + minimapPx + 24)
	local bottomSafeY = view.Y - 10
	local leftSafeX = math.max(view.X * 0.44, 180)
	local rightSafeX = view.X - 10
	local hotbarHalfW = math.min(view.X * 0.34, 240)
	local hotbarRightX = view.X * 0.5 + hotbarHalfW
	local hotbarTopY = view.Y - math.round(80 * scale)

	local function clampPos(p: Vector2, btnPx: number): Vector2
		local half = btnPx / 2
		local minX = leftSafeX + half
		local maxX = math.max(minX, rightSafeX - half)
		local minY = topSafeY + half
		local maxY = math.max(minY, bottomSafeY - half)
		local x = math.clamp(p.X, minX, maxX)
		local y = math.clamp(p.Y, minY, maxY)
		-- Keep clear of the bottom-centre hotbar.
		if x - half < hotbarRightX and y + half > hotbarTopY then
			y = math.max(topSafeY + half, hotbarTopY - half - 6)
		end
		-- Keep clear of Roblox's right-side jump button.
		local delta = Vector2.new(x, y) - centre
		local minDist = jumpSize / 2 + half + 6
		local dist = delta.Magnitude
		if dist < minDist then
			local dir = if dist > 0.01 then delta.Unit else Vector2.new(-1, 0)
			local pushed = centre + dir * minDist
			x = math.clamp(pushed.X, leftSafeX + half, rightSafeX - half)
			y = math.clamp(pushed.Y, topSafeY + half, bottomSafeY - half)
		end
		return Vector2.new(math.round(x), math.round(y))
	end

	local main = buttons.Main
	main.Visible = false
	local driving = not building and HudBus.GetState("BoatBoost") == true -- at the wheel of a boat with a boost
	local seated = not building and HudBus.GetState("BoatSeats") == true -- sitting in a boat (any seat)
	for _, info in list do
		local ok = true
		if info.Name == "Boost" then
			if driving then
				-- big and round, straight left of the jump button (where the main button sits on foot)
				local boost = buttons.Boost
				setBtnSize("Boost", big)
				boost.TextSize = math.round(34 * scale)
				local k = UiTheme.KINDS.main
				UiTheme.Gloss(boost, k[1], k[2])
				UiTheme.Outline(boost, k[3], 4)
				local p = clampPos(centre - Vector2.new(jumpSize / 2 + gap + big / 2, 0), big)
				boost.Position = UDim2.fromOffset(p.X, p.Y)
				boost.Visible = true
			end
			ok = false -- placed by hand, not on the arc
		elseif info.Name == "Main" then
			local action = if driving then nil else mainAction()
			if action then
				-- Big, straight left of the jump button: the one button a thumb finds without looking.
				setBtnSize("Main", big)
				main.TextSize = math.round(22 * scale)
				main.Text = if action == "Fish" then FISH_TEXT[HudBus.GetState("FishState") or "Idle"] or FISH_TEXT.Idle
					else MAIN_TEXT[action]
				main.TextColor3 = if HudBus.GetState("FishState") == "Bite" then GOLD else LIGHT
				local k = UiTheme.KINDS[if action == "Hit" or action == "Shoot" or action == "Drop" then "close" elseif action == "Fish" then "info" else "go"]
				UiTheme.Gloss(main, k[1], k[2])
				UiTheme.Outline(main, k[3], 4)
				local p = clampPos(centre - Vector2.new(jumpSize / 2 + gap + big / 2, 0), big)
				main.Position = UDim2.fromOffset(p.X, p.Y)
				main.Visible = true
			end
			ok = false -- placed by hand, not on the arc
		elseif info.Name == "Run" then
			ok = Config.SPRINT ~= nil and Config.SPRINT.Enabled and not driving and not seated -- no running in a boat
		elseif info.Name == "Seat" then
			ok = seated
		elseif info.Name == "Dive" then
			ok = not driving and not seated and HudBus.GetState("Swimming") == true and HudBus.GetState("SwimDeep") ~= true
			if ok and not main.Visible then
				local dive = buttons.Dive
				setBtnSize("Dive", big)
				dive.TextSize = math.round(34 * scale)
				local k = UiTheme.KINDS.info
				UiTheme.Gloss(dive, k[1], k[2])
				UiTheme.Outline(dive, k[3], 4)
				local p = clampPos(centre - Vector2.new(jumpSize / 2 + gap + big / 2, 0), big)
				dive.Position = UDim2.fromOffset(p.X, p.Y)
				dive.Visible = true
				ok = false -- placed by hand, not on the arc
			elseif ok then
				setBtnSize("Dive", size)
				buttons.Dive.TextSize = math.round(24 * scale)
				UiTheme.Outline(buttons.Dive, UiTheme.KINDS.info[3], 3) -- back to the small buttons' outline
			end
		elseif info.Name == "Kick" then
			ok = not driving and not seated and HudBus.GetState("SwimDeep") == true
			if ok then
				buttons.Kick.TextSize = math.round(26 * scale)
			end
		elseif info.Name == "SwimUp" or info.Name == "SwimDown" then
			if not driving and not seated and HudBus.GetState("SwimDeep") == true then
				-- a column left of where the big button sits (shown or not), Down level with the jump button. One small
				-- button's room is kept free between them: the fight Dodge button (a/fight-feel) sits right left of the big one.
				local b = buttons[info.Name]
				local small = math.clamp(math.round(size * 0.8), 38, size)
				local x = centre.X - (jumpSize / 2 + gap * 3 + big + size) - small / 2
				local y = if info.Name == "SwimDown" then centre.Y - 4 else centre.Y - 4 - small - 10
				setBtnSize(info.Name, small)
				b.TextSize = math.round(26 * scale)
				local p = clampPos(Vector2.new(x, y), small)
				b.Position = UDim2.fromOffset(p.X, p.Y)
				b.Visible = true
			end
			ok = false -- placed by hand, not on the arc
		elseif info.Name == "Gull" then
			ok = player:GetAttribute("HasPet") == true
		elseif info.Name == "Grab" then
			-- only beside a tool's big button; with empty hands the big button is Grab itself
			ok = not driving and HudBus.GetState("GrabNear") == true and player:GetAttribute("Carrying") == nil
				and main.Visible and mainAction() ~= "Grab"
		end
		if ok then
			setBtnSize(info.Name, size)
			if info.Name ~= "Dive" and info.Name ~= "Kick" then
				buttons[info.Name].TextSize = smallTextSize
			end
			table.insert(shown, buttons[info.Name])
		end
	end
	local radius = jumpSize / 2 + gap + size / 2
	local from, to = if building then ARC_FROM else SMALL_FROM, if building then ARC_TO else SMALL_TO
	if #shown > 1 then
		-- Far enough out that neighbours don't touch: chord between them >= size + 6.
		local step = math.rad(to - from) / (#shown - 1)
		radius = math.max(radius, (size + 6) / (2 * math.sin(step / 2)))
	end
	for i, b in shown do
		local t = if #shown == 1 then 0.5 else (i - 1) / (#shown - 1)
		local angle = math.rad(from + (to - from) * t)
		local p = clampPos(centre + Vector2.new(math.cos(angle), math.sin(angle)) * radius, size)
		b.Position = UDim2.fromOffset(p.X, p.Y)
		b.Visible = true
	end
	gui:SetAttribute("Shown", #shown + (if main.Visible then 1 else 0)) -- for tests
	gui:SetAttribute("Main", if main.Visible then mainAction() else nil)
end

local function updateFishText()
	layout() -- the main button's text follows the fishing state
end

-- Menu: one expandable button ------------------------------------------------------------------------

local MENUS = {
	{ Name = "Inventory", Text = "🎒" },
	{ Name = "ShipsLog", Text = "📖" }, -- the fish book is a tab in the Log (brother A 2026-12-10: "remove fish tab")
	{ Name = "Crew", Text = "👥" },
	-- Emotes left the menu (brother A 2026-12-10: "remove emotes from drop-down in game"); 2026-12-12 our own emotes are gone: Roblox has its own).
	-- Controls left the menu too: only in ⚙️ Settings (brother A 2026-12-11 "controls are only in settings").
	{ Name = "Settings", Text = "Gear" }, -- LobbyExtras.client.luau: music, sounds, codes, Controls
}

-- Top-left under Roblox's top bar, above the objective card; the list opens as a row to its right. The right side
-- stays free for the camera thumb (brother A 2026-12-09: "not right, they have to look around in that side").
local menuSize = Config.MOBILE_HUD_MENU_SIZE
local MENU_TOP = GuiService:GetGuiInset().Y + 8 -- screen pixels (this gui ignores the inset)
local menuButton = Instance.new("TextButton")
menuButton.Name = "Menu"
menuButton.AnchorPoint = Vector2.new(0, 0.5)
menuButton.Position = UDim2.new(0, 16, 0, MENU_TOP)
menuButton.Size = UDim2.fromOffset(menuSize, menuSize)
menuButton.BackgroundColor3 = DARK
menuButton.BackgroundTransparency = 0.25
menuButton.Font = Enum.Font.GothamBold
menuButton.TextSize = 26
menuButton.TextColor3 = LIGHT
menuButton.Text = "📋"
menuButton.Parent = gui
local menuBtnConstraint = Instance.new("UISizeConstraint")
menuBtnConstraint.MinSize = Vector2.new(36, 36)
menuBtnConstraint.MaxSize = Vector2.new(menuSize, menuSize)
menuBtnConstraint.Parent = menuButton
UiTheme.Chunky(menuButton, "main")
corner(menuButton, UDim.new(0.5, 0))

local menuList = Instance.new("Frame")
menuList.Name = "MenuList"
menuList.AnchorPoint = Vector2.new(0, 0)
menuList.Size = UDim2.fromOffset(menuSize, #MENUS * (menuSize + 6))
menuList.BackgroundTransparency = 1
menuList.Visible = false
menuList.Parent = gui

local listLayout = Instance.new("UIListLayout")
listLayout.FillDirection = Enum.FillDirection.Vertical -- opens downward (brother A 2026-12-10: "it covers too much UI")
listLayout.HorizontalAlignment = Enum.HorizontalAlignment.Left
listLayout.Padding = UDim.new(0, 6)
listLayout.SortOrder = Enum.SortOrder.LayoutOrder
listLayout.Parent = menuList

local function setMenuOpen(open: boolean)
	menuList.Visible = open
	menuButton.Text = if open then "X" else "📋"
end

local menuEntries: { TextButton } = {}
local menuEntryConstraints: { UISizeConstraint } = {}
for i, info in MENUS do
	local entry = Instance.new("TextButton")
	entry.Name = info.Name
	entry.LayoutOrder = i
	entry.Size = UDim2.fromOffset(menuSize, menuSize)
	entry.BackgroundColor3 = DARK
	entry.BackgroundTransparency = 0.3
	entry.Font = Enum.Font.GothamBold
	entry.TextSize = 26
	entry.TextColor3 = LIGHT
	entry.Parent = menuList
	local c = Instance.new("UISizeConstraint")
	c.MinSize = Vector2.new(36, 36)
	c.MaxSize = Vector2.new(menuSize, menuSize)
	c.Parent = entry
	table.insert(menuEntries, entry)
	table.insert(menuEntryConstraints, c)
	Icons.Put(entry, info.Text, 6)
	if info.Name == "ShipsLog" then -- the kid's spiral notebook (NotebookIcon), not the book picture
		local pic = entry:FindFirstChild("Pic")
		if pic then
			pic:Destroy()
		end
		entry.Text = ""
		require(script.Parent:WaitForChild("NotebookIcon")).Draw(entry)
	end
	UiTheme.Chunky(entry, "info")
	corner(entry, UDim.new(0.5, 0))
	entry.Activated:Connect(function()
		setMenuOpen(false)
		HudBus.Toggle(info.Name)
	end)
end

menuButton.Activated:Connect(function()
	setMenuOpen(not menuList.Visible)
end)

-- In Roblox's top bar, right next to the chat button (GuiService.TopbarInset is the free part of the bar);
-- the list drops down under it. Brother A 2026-12-10: "move it next to chat and it expands downward instead".
local function placeMenu()
	local view = camera.ViewportSize
	local scale = viewportScale(view)
	local bar = GuiService.TopbarInset
	local barHeight = if bar.Height > 0 then bar.Height else 58
	local scaledMenu = math.clamp(math.round(menuSize * scale), 38, menuSize)
	local size = math.min(scaledMenu, math.max(38, barHeight - 10))
	local x = if bar.Width > 0 then bar.Min.X + 6 else 16 + 2 * 50
	menuButton.Size = UDim2.fromOffset(size, size)
	menuButton.TextSize = math.max(18, math.round(26 * scale))
	menuBtnConstraint.MaxSize = Vector2.new(size, size)
	menuButton.Position = UDim2.fromOffset(x, bar.Min.Y + barHeight / 2)
	menuList.Size = UDim2.fromOffset(size, #MENUS * (size + 6))
	menuList.Position = UDim2.fromOffset(x, bar.Min.Y + barHeight + 6)
	for i, entry in menuEntries do
		entry.Size = UDim2.fromOffset(size, size)
		entry.TextSize = math.max(18, math.round(26 * scale))
		menuEntryConstraints[i].MaxSize = Vector2.new(size, size)
	end
end
GuiService:GetPropertyChangedSignal("TopbarInset"):Connect(placeMenu)
placeMenu()

-- Show / hide and keep the arc in place ---------------------------------------------------------------

-- On the Dock, or joined and the server hasn't said yet (everyone joins on the Dock).
local function onDock(): boolean
	local v = player:GetAttribute("InLobby")
	if v == nil then
		return Config.LOBBY.Enabled == true
	end
	return v == true
end

local function isBlocked(): boolean
	return onDock()
		or player:GetAttribute("PanelOpen") == true
		or player:GetAttribute("InCutscene") ~= nil
end

local function refresh()
	-- None in the Dock lobby, open modals (PanelOpen), or cutscenes:
	local on = Config.MOBILE_HUD_ENABLED and HudBus.IsTouch() and not isBlocked()
	gui.Enabled = on
	if not on then
		setMenuOpen(false)
		releaseHeld()
		return
	end
	-- Match the TouchGui's inset setting so the arc lines up with the jump button.
	local touchGui = playerGui:FindFirstChild("TouchGui")
	if touchGui and touchGui:IsA("ScreenGui") then
		gui.IgnoreGuiInset = touchGui.IgnoreGuiInset
	end
	placeMenu()
	layout()
	updateFishText()
end

-- The roll's recharge on the 🏃 button: a dark disc over it that shrinks to nothing.
local dodgeCool = Instance.new("Frame")
dodgeCool.Name = "Cool"
dodgeCool.AnchorPoint = Vector2.new(0.5, 0.5)
dodgeCool.Position = UDim2.fromScale(0.5, 0.5)
dodgeCool.Size = UDim2.fromScale(0, 0)
dodgeCool.BackgroundColor3 = Color3.new(0, 0, 0)
dodgeCool.BackgroundTransparency = 0.35
dodgeCool.ZIndex = 5
dodgeCool.Parent = buttons.Run
corner(dodgeCool, UDim.new(0.5, 0))
local dodgeTween: Tween? = nil
local function showDodgeCool()
	local readyAt = HudBus.GetState("DodgeReadyAt")
	local left = if typeof(readyAt) == "number" then readyAt - os.clock() else 0
	if dodgeTween then
		dodgeTween:Cancel()
	end
	if left <= 0 then
		dodgeCool.Size = UDim2.fromScale(0, 0)
		return
	end
	dodgeCool.Size = UDim2.fromScale(1, 1)
	local tween = TweenService:Create(dodgeCool, TweenInfo.new(left, Enum.EasingStyle.Linear), { Size = UDim2.fromScale(0, 0) })
	dodgeTween = tween
	tween:Play()
end

-- How far a roll goes (food + water): a thin bar on the 🏃 button's left side that fills from the bottom, no words.
local powerBack = Instance.new("Frame")
powerBack.Name = "Power"
powerBack.AnchorPoint = Vector2.new(1, 0.5)
powerBack.Position = UDim2.new(0, -4, 0.5, 0)
powerBack.Size = UDim2.new(0, 8, 0.8, 0)
powerBack.BackgroundColor3 = DARK
powerBack.BackgroundTransparency = 0.3
powerBack.Parent = buttons.Run
corner(powerBack, UDim.new(0.5, 0))
local powerFill = Instance.new("Frame")
powerFill.AnchorPoint = Vector2.new(0.5, 1)
powerFill.Position = UDim2.fromScale(0.5, 1)
powerFill.Size = UDim2.fromScale(1, 1)
powerFill.BackgroundColor3 = Color3.fromRGB(90, 200, 255)
powerFill.Parent = powerBack
corner(powerFill, UDim.new(0.5, 0))
local function showPower()
	local p = HudBus.GetState("DodgePower")
	local v = if typeof(p) == "number" then math.clamp(p, 0, 1) else 1
	powerFill.Size = UDim2.fromScale(1, v)
	powerFill.BackgroundColor3 = if v < 0.25 then Color3.fromRGB(255, 120, 80) else Color3.fromRGB(90, 200, 255)
end
showPower()

HudBus.StateChanged:Connect(function(key: string)
	if key == "DodgeReadyAt" then
		showDodgeCool()
		return
	end
	if key == "DodgePower" then
		showPower()
		return
	end
	if key == "Sprinting" then
		local on = HudBus.GetState("Sprinting") == true
		buttons.Run.TextColor3 = if on then GOLD else LIGHT
		local k = UiTheme.KINDS[if on then "main" else "info"]
		UiTheme.Gloss(buttons.Run, k[1], k[2])
		return
	end
	if key == "Building" or key == "Tool" then
		refresh()
	elseif key == "BoatBoost" or key == "BoatSeats" or key == "Swimming" or key == "SwimDeep" then
		layout()
	elseif key == "FishState" or key == "GrabNear" or key == "IguanaNear" or key == "DogNear" or key == "BirdNear" or key == "HunterNear" or key == "GatorNear" or key == "MutantNear" then
		updateFishText()
		layout()
	end
end)
UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(refresh)
player:GetAttributeChangedSignal("ForceMobileHud"):Connect(refresh)
player:GetAttributeChangedSignal("HasPet"):Connect(refresh)
player:GetAttributeChangedSignal("Carrying"):Connect(refresh)
player:GetAttributeChangedSignal("InLobby"):Connect(refresh)
player:GetAttributeChangedSignal("PanelOpen"):Connect(refresh)
mimicsFolder.ChildAdded:Connect(refresh)
mimicsFolder.ChildRemoved:Connect(refresh)
camera:GetPropertyChangedSignal("ViewportSize"):Connect(refresh)
refresh()
-- A cutscene (the wake-up, a boss intro) hides every HUD and turns them back on after; if that leaves this one off
-- (it was off at that moment), the phone had no menu and no buttons at all (2026-12-10 phone test): check again.
player:GetAttributeChangedSignal("InCutscene"):Connect(function()
	refresh()
	if player:GetAttribute("InCutscene") == nil then
		task.delay(0.5, refresh)
	end
end)
task.spawn(function()
	while true do
		task.wait(2)
		if not gui.Enabled and not isBlocked()
			and Config.MOBILE_HUD_ENABLED and HudBus.IsTouch()
		then
			refresh()
		end
	end
end)

-- Studio only, for tests: gui.TestPress:Fire("Hook", true) presses a button the way a finger does
-- (arc button names; "Menu" opens/closes the menu; a menu entry name like "Craft" taps that entry).
if RunService:IsStudio() then
	local testPress = Instance.new("BindableEvent")
	testPress.Name = "TestPress"
	testPress.Parent = gui
	testPress.Event:Connect(function(name: string, down: boolean)
		local info = infoByName[name]
		local action = if name == "Main" then mainAction() else info and info.Action
		if info and info.Toggle then
			HudBus.Toggle(info.Toggle)
		elseif action then
			HudBus.Action(action, down)
		elseif name == "Menu" then
			setMenuOpen(not menuList.Visible)
		elseif menuList:FindFirstChild(name) then
			setMenuOpen(false)
			HudBus.Toggle(name)
		end
	end)
end

-- The TouchGui (and its jump button) can show up or move after we start: check now and then.
task.spawn(function()
	while true do
		task.wait(0.3) -- enemies walk in and out of range: keep the main button current
		if gui.Enabled then
			layout()
		end
	end
end)
