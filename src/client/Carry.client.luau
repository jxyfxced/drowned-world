--!strict
-- Carrying things in the air (CarryService; brother A 2026-12-09, like 99 Nights). While you carry something:
--   it floats where your mouse points (phones: in front of you), up to Config.CARRY_REACH away;
--   click / the big ✋ button lets go: over the 🔥 fire, the ⚙ shredder or on the deck;
--   B / the 🎒 button puts a barrel in your bag.
-- Not carrying: point at a loose thing on your raft and click (phones: tap it) to pick it up.
-- A label shows what letting go will do ("🔥 Let go!") so kids see it before they try.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local ItemInfo = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("ItemInfo"))
local HudBus = require(script.Parent:WaitForChild("HudBus"))

local player = Players.LocalPlayer
local camera = workspace.CurrentCamera
local carryEvent = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("Carry") :: RemoteEvent
local looseFolder = workspace:WaitForChild("Loose")

local held: BasePart? = nil
local hover: BasePart? = nil
local popUntil = 0

local gui = Instance.new("ScreenGui")
gui.Name = "Carry"
gui.ResetOnSpawn = false
gui.DisplayOrder = 4
gui.Parent = player:WaitForChild("PlayerGui")

local function round(g: GuiObject, r: number)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, r)
	c.Parent = g
end

-- Things the campfire burns get a 🔥 in their name (99 Nights' "🔥 Log" tags).
local function fuelTag(item: string): string
	return (if Config.FIRE_ITEMS[item] then "🔥 " else "") .. ItemInfo.Label(item)
end

local hint = Instance.new("TextLabel")
hint.Name = "CarryHint"
hint.AnchorPoint = Vector2.new(0.5, 1)
hint.Position = UDim2.new(0.5, 0, 1, -170)
hint.Size = UDim2.fromOffset(300, 46)
hint.BackgroundColor3 = Color3.fromRGB(25, 25, 31)
hint.BackgroundTransparency = 0.2
hint.TextColor3 = Color3.new(1, 1, 1)
hint.Font = Enum.Font.FredokaOne
hint.TextSize = 26
hint.Visible = false
hint.Parent = gui
round(hint, 12)
-- On a phone 170 px up from the bottom is the middle of the screen (brother A's screenshot: "Small Gas" mid-view):
-- there it sits small at the top instead, under the day counter.
local function placeHint()
	if HudBus.IsTouch() then
		hint.AnchorPoint = Vector2.new(0.5, 0)
		hint.Position = UDim2.new(0.5, 0, 0, 104)
		hint.Size = UDim2.fromOffset(220, 34)
		hint.TextSize = 20
	end
end
placeHint()
task.delay(2, placeHint) -- touch can be found a moment after start

local function bigButton(text: string, color: Color3, x: number): TextButton
	local b = Instance.new("TextButton")
	b.AnchorPoint = Vector2.new(1, 1)
	b.Position = UDim2.new(1, x, 1, -150)
	b.Size = UDim2.fromOffset(96, 96)
	b.BackgroundColor3 = color
	b.TextColor3 = Color3.new(1, 1, 1)
	b.Font = Enum.Font.FredokaOne
	b.TextSize = 40
	b.Text = text
	b.Visible = false
	b.Parent = gui
	round(b, 48)
	local s = Instance.new("UIStroke")
	s.Color = Color3.new(1, 1, 1)
	s.Thickness = 3
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	s.Parent = b
	return b
end
-- PC: a labelled Drop button. Phones: the big main action button turns into "Drop" (MobileHud), so this one hides
-- there (it sat under the Run / Gull buttons on phones: brother A 2026-12-10 "you catch something and can't drop it").
local dropButton = bigButton("✋\nDrop", Color3.fromRGB(230, 120, 40), -20)
dropButton.TextSize = 24
local bagButton = bigButton("🎒", Color3.fromRGB(60, 130, 200), -126)
-- Sack out and something in it: take the last thing out into your hands (key G).
local unsackButton = bigButton("📤", Color3.fromRGB(60, 130, 200), -20)

local function sackOut(): boolean
	return HudBus.GetState("Tool") == "Sack"
end

-- "3/5" over your head while the Sack is out (99 Nights shows the sack count there). Local only.
local sackTag = Instance.new("BillboardGui")
sackTag.Name = "SackCount"
sackTag.Size = UDim2.fromOffset(110, 50)
sackTag.StudsOffset = Vector3.new(0, 3.4, 0)
sackTag.AlwaysOnTop = true
sackTag.Enabled = false
sackTag.Parent = player:WaitForChild("PlayerGui") -- a BillboardGui inside a ScreenGui never draws
local sackText = Instance.new("TextLabel")
sackText.Size = UDim2.fromScale(1, 1)
sackText.BackgroundTransparency = 1
sackText.TextScaled = true
sackText.Font = Enum.Font.LuckiestGuy
sackText.TextColor3 = Color3.new(1, 1, 1)
sackText.TextStrokeTransparency = 0
sackText.Parent = sackTag
local function refreshSack()
	local n = player:GetAttribute("SackCount")
	n = if typeof(n) == "number" then n else 0
	local max = (player:GetAttribute("SackMax") :: number?) or Config.SACK_SIZE
	sackText.Text = `{n}/{max}`
	sackText.TextColor3 = if n >= max then Color3.fromRGB(255, 90, 80) else Color3.new(1, 1, 1)
	local head = player.Character and player.Character:FindFirstChild("Head")
	sackTag.Adornee = head
	sackTag.Enabled = sackOut() and head ~= nil
	unsackButton.Visible = sackOut() and n > 0 and held == nil and HudBus.IsTouch()
	-- 📤 sits where the 🎒 Store button does (right of the tool bar; they never show together): at its old corner spot
	-- it sat on the jump button and the Run / Grab arc on tablets.
	unsackButton.AnchorPoint = Vector2.new(0.5, 1)
	unsackButton.Position = UDim2.new(0.5, 230, 1, -20)
	unsackButton.Size = UDim2.fromOffset(80, 80)
end
player:GetAttributeChangedSignal("SackCount"):Connect(refreshSack)
player:GetAttributeChangedSignal("SackMax"):Connect(refreshSack)
HudBus.StateChanged:Connect(function(key: string)
	if key == "Tool" then
		refreshSack()
	end
end)

local highlight = Instance.new("Highlight")
highlight.FillTransparency = 1
highlight.OutlineColor = Color3.fromRGB(255, 230, 120)
highlight.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop

local function rootOf(): BasePart?
	local r = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	return if r and r:IsA("BasePart") then r else nil
end

-- Where would letting go put it? (same rule as the server: flat distance to the station)
local function dropTarget(part: BasePart): string?
	local item = part:GetAttribute("Item")
	local rafts = workspace:FindFirstChild("Rafts")
	if not rafts then
		return nil
	end
	for _, d in rafts:GetDescendants() do
		if d:IsA("BasePart") and (d.Name == "FireCore" or d.Name == "Shredder") then
			local off = part.Position - d.Position
			if Vector3.new(off.X, 0, off.Z).Magnitude <= Config.CARRY_DROP_RADIUS and math.abs(off.Y) <= 10 then
				if d.Name == "FireCore" and Config.FIRE_ITEMS[item] then
					return "🔥 Let go!"
				elseif d.Name == "Shredder" and (item == "Junk" or Config.HAND_CATCH[item]) then
					return "⚙️ Let go!"
				end
			end
		end
	end
	return nil
end

-- "Put it here" box (brother A 2026-12-10: "depending on what you pick up it gives the object you're supposed to put it
-- in a transparent grey or red box"): while you carry something, the station it belongs in gets a see-through box with
-- a bobbing arrow: red = the fire (gas cans, planks), grey = the shredder (junk). It glows brighter once letting go
-- would put it in. Local only.
local goalBox = Instance.new("Part")
goalBox.Name = "CarryGoal"
goalBox.Anchored = true
goalBox.CanCollide = false
goalBox.CanQuery = false
goalBox.CanTouch = false
goalBox.CastShadow = false
goalBox.Material = Enum.Material.ForceField
local goalEdge = Instance.new("SelectionBox")
goalEdge.Adornee = goalBox
goalEdge.LineThickness = 0.08
goalEdge.SurfaceTransparency = 1
goalEdge.Parent = goalBox
local goalArrow = Instance.new("BillboardGui")
goalArrow.Size = UDim2.fromOffset(70, 70)
goalArrow.AlwaysOnTop = true
goalArrow.LightInfluence = 0
goalArrow.Adornee = goalBox
goalArrow.Parent = goalBox
local arrowText = Instance.new("TextLabel")
arrowText.Size = UDim2.fromScale(1, 1)
arrowText.BackgroundTransparency = 1
arrowText.Font = Enum.Font.FredokaOne
arrowText.TextScaled = true
arrowText.TextStrokeTransparency = 0
arrowText.Text = "⬇"
arrowText.Parent = goalArrow
local GOAL_RED, GOAL_GREY = Color3.fromRGB(255, 70, 50), Color3.fromRGB(205, 210, 220)
local GOAL_GREEN = Color3.fromRGB(110, 230, 120)
-- Flashing outlines (brother A 2026-12-10: "what you have grabbed in air will have outline too, if transparent box
-- don't show up, use flashing red or white outline instead depending on where you can drop it"):
--   the station it belongs in flashes white; the thing in your hands flashes white where letting go is fine (a
--   station or the deck) and red over the open water (it would float off).
local goalGlow = Instance.new("Highlight")
goalGlow.Name = "CarryGoalGlow"
goalGlow.FillTransparency = 1
goalGlow.OutlineColor = Color3.new(1, 1, 1)
goalGlow.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
local heldGlow = Instance.new("Highlight")
heldGlow.Name = "CarryHeldGlow"
heldGlow.FillTransparency = 0.85
heldGlow.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
local deckParams = RaycastParams.new()
deckParams.FilterType = Enum.RaycastFilterType.Include
local function overDeck(at: Vector3): boolean
	local rafts = workspace:FindFirstChild("Rafts")
	if not rafts then
		return false
	end
	deckParams.FilterDescendantsInstances = { rafts }
	return workspace:Raycast(at, Vector3.new(0, -30, 0), deckParams) ~= nil
end

-- The station on your raft (the nearest one) that `item` belongs in: its part and the box colour.
local function goalFor(item: string): (BasePart?, Color3?)
	-- Caught materials and junk go in the shredder (it fills the store on the workbench); gas cans in the fire.
	local want = if item == "Junk" or Config.HAND_CATCH[item] then "Shredder"
		elseif Config.FIRE_ITEMS[item] then "FireCore" else nil
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local rafts = workspace:FindFirstChild("Rafts")
	if not want or not root or not rafts then
		return nil, nil
	end
	local best, bestD = nil, 160
	for _, d in rafts:GetDescendants() do
		if d.Name == want and d:IsA("BasePart") then
			local dist = (d.Position - root.Position).Magnitude
			if dist < bestD then
				best, bestD = d, dist
			end
		end
	end
	return best, if want == "FireCore" then GOAL_RED elseif want == "Shredder" and Config.HAND_CATCH[item] then GOAL_GREEN else GOAL_GREY
end

local function showGoal(item: string?, ready: boolean)
	local target, colour = nil, nil
	if item then
		target, colour = goalFor(item)
	end
	if not target or not colour then
		goalBox.Parent = nil
		goalGlow.Parent = nil
		return
	end
	local flash = 0.5 + 0.5 * math.sin(os.clock() * 8)
	goalGlow.Adornee = target
	goalGlow.OutlineTransparency = if ready then 0 else flash * 0.7
	goalGlow.Parent = target
	local size = if target.Name == "FireCore" then Vector3.new(7, 6, 7) else target.Size + Vector3.new(1.4, 2.2, 1.4)
	local base = if target.Name == "FireCore" then target.Position + Vector3.new(0, 1.2, 0) else target.Position + Vector3.new(0, 0.6, 0)
	local pulse = 0.5 + 0.5 * math.sin(os.clock() * 5)
	goalBox.Size = size
	goalBox.CFrame = CFrame.new(base)
	goalBox.Color = colour
	goalBox.Transparency = if ready then 0.25 else 0.45 + pulse * 0.15
	goalEdge.Color3 = colour
	goalEdge.LineThickness = if ready then 0.16 else 0.08
	arrowText.TextColor3 = colour
	goalArrow.StudsOffset = Vector3.new(0, size.Y / 2 + 1.6 + pulse * 0.8, 0)
	goalBox.Parent = workspace
end

local function aimPoint(): Vector3?
	local root = rootOf()
	if not root then
		return nil
	end
	if HudBus.AutoAim() then
		return nil -- the server holds it in front of you
	end
	local m = UserInputService:GetMouseLocation()
	local ray = camera:ViewportPointToRay(m.X, m.Y)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local ignore: { Instance } = { looseFolder }
	if player.Character then
		table.insert(ignore, player.Character)
	end
	params.FilterDescendantsInstances = ignore
	local hit = workspace:Raycast(ray.Origin, ray.Direction * 200, params)
	local p = if hit then hit.Position + Vector3.new(0, 2, 0) else ray.Origin + ray.Direction * 40
	local off = p - root.Position
	if off.Magnitude > Config.CARRY_REACH then
		-- Pointing far away (the sea): keep it close in front of you, in that direction.
		local flatDir = Vector3.new(off.X, 0, off.Z)
		flatDir = if flatDir.Magnitude > 1e-3 then flatDir.Unit else root.CFrame.LookVector
		p = root.Position + flatDir * Config.CARRY_HOLD_DISTANCE + Vector3.new(0, 1, 0)
	end
	return p
end

local function refreshButtons()
	local carrying = held ~= nil
	-- No on-screen buttons on PC or controller (brother A 2026-12-10: "on pc and controller no hud ... use the pc
	-- controls"): click / R2 lets go, and with the Sack out it goes in the sack. Phones: the big main button is "Drop"
	-- (MobileHud) and a round 🎒 Store button shows only while the Sack is out ("only can store when you grab them,
	-- open sack").
	dropButton.Visible = false
	bagButton.Visible = carrying and sackOut() and HudBus.IsTouch()
	if HudBus.IsTouch() then
		-- Phones: the bag button sits right of the tool bar, clear of Run / Gull and the main button.
		bagButton.AnchorPoint = Vector2.new(0.5, 1)
		bagButton.Position = UDim2.new(0.5, 230, 1, -20)
		bagButton.Size = UDim2.fromOffset(80, 80)
	end
	refreshSack()
end

local function letGo()
	if held then
		carryEvent:FireServer("Drop")
	end
end
local function bag()
	if held then
		carryEvent:FireServer("Bag")
	end
end
dropButton.Activated:Connect(letGo)
-- "Drop" is also the controller's B (PadMap): with empty hands it grabs the nearest loose thing instead, so a
-- controller can grab while R2 fishes / chops (brother A 2026-12-11: "the action button near grabbables blocks fishing").
HudBus.RegisterAction("Drop", function(down: boolean)
	if not down then
		return
	end
	if held then
		letGo()
	elseif HudBus.IsGamepad() then
		HudBus.Action("Grab", true)
	end
end)
bagButton.Activated:Connect(bag)
local function unsack()
	carryEvent:FireServer("Unsack")
end
unsackButton.Activated:Connect(unsack)
-- Controller Y (PadMap; brother A 2026-12-12: "a button to take stuff out your sack on controller"): the last thing
-- in the sack comes out, like F on PC and the 📤 button on a phone. The server checks the sack.
HudBus.RegisterAction("Unsack", function(down: boolean)
	if down and not held and ((player:GetAttribute("SackCount") :: number?) or 0) > 0 then
		unsack()
	end
end)

-- Into the sack: a copy of the thing flies to you and shrinks (the server takes the real one).
local function sackIt(part: BasePart?)
	local root = rootOf()
	if not (part and root) or (part.Position - root.Position).Magnitude > Config.SACK_REACH then
		return
	end
	carryEvent:FireServer("Sack", part)
	local ghost = part:Clone()
	ghost:ClearAllChildren()
	ghost.Anchored = true
	ghost.CanCollide = false
	ghost.Parent = workspace
	part.Transparency = 1
	local t = TweenService:Create(ghost, TweenInfo.new(0.28, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { CFrame = root.CFrame, Size = ghost.Size * 0.2 })
	t:Play()
	t.Completed:Once(function()
		ghost:Destroy()
	end)
	task.delay(1, function()
		if part.Parent then
			part.Transparency = 0 -- the server said no (sack full)
		end
	end)
end

local function tryGrab(part: BasePart?)
	local root = rootOf()
	if part and root and (part.Position - root.Position).Magnitude <= Config.CARRY_REACH + 2 then
		carryEvent:FireServer("Grab", part)
	end
end

local function looseAt(screen: Vector2): BasePart?
	local ray = camera:ViewportPointToRay(screen.X, screen.Y)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { looseFolder }
	local hit = workspace:Raycast(ray.Origin, ray.Direction * 200, params)
	local p = hit and hit.Instance
	while p and p.Parent ~= looseFolder do
		p = p.Parent
	end
	return if p and p:IsA("BasePart") then p else nil
end

UserInputService.InputBegan:Connect(function(input, processed)
	if processed then
		return
	end
	if input.UserInputType == Enum.UserInputType.MouseButton1 then
		if not hover and not held then
			-- RenderStepped may not have seen the mouse yet: look under it now.
			local p = looseAt(UserInputService:GetMouseLocation())
			local root = rootOf()
			if p and root and p:GetAttribute("StolenBy") == nil and (p.Position - root.Position).Magnitude <= Config.CARRY_REACH + 2 then
				hover = p
			end
		end
		if held and sackOut() then
			bag() -- Sack out: what you hold goes in the sack
		elseif held then
			letGo()
		elseif hover and sackOut() then
			sackIt(hover)
		elseif hover then
			tryGrab(hover)
		end
	elseif input.KeyCode == Enum.KeyCode.ButtonR2 and held then
		if sackOut() then bag() else letGo() end -- controller
	elseif input.KeyCode == Enum.KeyCode.B and held then
		bag()
	elseif input.KeyCode == Enum.KeyCode.F and HudBus.GetState("Tool") ~= "Hook" then
		-- F is the sack key, whatever tool is out (99 Nights: aim + F stores, F again takes the last one out).
		-- G stays the Bag. With the net out, F throws the net (Hook.client).
		if held then
			bag()
		elseif hover then
			sackIt(hover)
		elseif ((player:GetAttribute("SackCount") :: number?) or 0) > 0 then
			unsack()
		end
	end
end)
UserInputService.TouchTapInWorld:Connect(function(pos, processed)
	if processed or held then
		return
	end
	if sackOut() then
		sackIt(looseAt(pos))
	else
		tryGrab(looseAt(pos))
	end
end)

-- The server can hand you a part it made this frame (a net catch, a thing out of the sack): the "Hold" event then
-- arrives before the part does, as nil, and the Drop button never showed (brother A 2026-12-10 "drop button does not
-- work"). So also follow the player's "Carrying" attribute and find the part by its CarriedBy mark.
local findingHeld = false
local function findHeld()
	if findingHeld then
		return
	end
	findingHeld = true
	task.spawn(function()
		for _ = 1, 20 do
			if held or player:GetAttribute("Carrying") == nil then
				break
			end
			for _, d in workspace:GetDescendants() do
				if d:IsA("BasePart") and d:GetAttribute("CarriedBy") == player.UserId then
					held = d
					refreshButtons()
					break
				end
			end
			task.wait(0.1)
		end
		findingHeld = false
	end)
end
player:GetAttributeChangedSignal("Carrying"):Connect(function()
	if player:GetAttribute("Carrying") == nil then
		if held then
			held = nil
			refreshButtons()
		end
	elseif not held then
		findHeld()
	end
end)

carryEvent.OnClientEvent:Connect(function(action, a, where)
	if action == "Hold" then
		if typeof(a) == "Instance" and a:IsA("BasePart") then
			held = a
		else
			findHeld()
		end
	elseif action == "Let" then
		held = nil
		local sound = if where == "Fire" then "FireLog"
			elseif where == "Shredder" then "Shred"
			elseif where == "Bag" then "Store" else nil
		if sound then
			local root = rootOf()
			require(script.Parent:WaitForChild("Audio")).Play(sound, if root then root.Position else nil)
			if sound == "FireLog" then -- the log lands, then the fire takes it
				task.delay(0.3, function()
					require(script.Parent:WaitForChild("Audio")).Play("FireWhoosh", if root then root.Position else nil)
				end)
			end
		end
		local text = if where == "Fire" then "🔥 Fire bigger!"
			elseif where == "Shredder" then (if Config.HAND_CATCH[a] then "⚙️ Into the store!" else "⚙️ Shredded!")
			elseif where == "Bag" then "🎒 In the sack!"
			elseif where == "Full" then "🎒 Sack full!"
			elseif where == "Opened" then "📦 Supplies in the store!"
			elseif where == "Thrown" then "🚁 Air drop coming!"
			elseif where == "Drank" then "🥤 Ahh!"
			elseif where == "Ate" then (if a == "Stew" then "🍲 Yum!" elseif a == "GrilledFish" then "🐟 Yum!" else "🍗 Yum!")
			else nil
		if text then
			hint.Text = text
			hint.Visible = true
			popUntil = os.clock() + 1.4
			hint.Size = UDim2.fromOffset(340, 56)
			TweenService:Create(hint, TweenInfo.new(0.3, Enum.EasingStyle.Back), { Size = UDim2.fromOffset(300, 46) }):Play()
		end
	end
	refreshButtons()
end)

-- Fire level up near you: a big pop "🔥 Fire level 3!" (the fireplace itself changes look on the server).
local function watchFire(raft: Instance)
	local last = raft:GetAttribute("FireLevel")
	raft:GetAttributeChangedSignal("FireLevel"):Connect(function()
		local now = raft:GetAttribute("FireLevel")
		local root = rootOf()
		local core = raft:FindFirstChild("FireCore", true)
		if typeof(now) == "number" and typeof(last) == "number" and now > last and root and core and core:IsA("BasePart")
			and (core.Position - root.Position).Magnitude < 90 then
			hint.Text = `🔥 Fire level {now}! Bigger fire!`
			hint.Visible = true
			popUntil = os.clock() + 2.5
			hint.Size = UDim2.fromOffset(420, 70)
			TweenService:Create(hint, TweenInfo.new(0.4, Enum.EasingStyle.Back), { Size = UDim2.fromOffset(340, 52) }):Play()
			require(script.Parent:WaitForChild("Audio")).Play("LevelUp", core.Position)
		end
		last = now
	end)
end
local raftsFolder = workspace:WaitForChild("Rafts")
raftsFolder.ChildAdded:Connect(watchFire)
for _, r in raftsFolder:GetChildren() do
	watchFire(r)
end

-- Phones: the nearest loose thing within reach, for the big "Grab" button (MobileHud). With the Sack out it goes
-- straight in the sack.
local function nearestLoose(): BasePart?
	local root = rootOf()
	if not root then
		return nil
	end
	local best, bestD = nil, Config.CARRY_REACH
	for _, p in looseFolder:GetChildren() do
		if p:IsA("BasePart") and p:GetAttribute("CarriedBy") == nil and p:GetAttribute("StolenBy") == nil then
			local d = (p.Position - root.Position).Magnitude
			if d < bestD then
				best, bestD = p, d
			end
		end
	end
	return best
end
HudBus.RegisterAction("Grab", function(down: boolean)
	if not down or held then
		return
	end
	local p = nearestLoose()
	if p and sackOut() then
		sackIt(p)
	elseif p then
		tryGrab(p)
	end
end)
task.spawn(function()
	while true do
		task.wait(0.3)
		local near = HudBus.AutoAim() and held == nil and nearestLoose() ~= nil
		if HudBus.GetState("GrabNear") ~= near then
			HudBus.SetState("GrabNear", near)
		end
	end
end)

local sendT = 0
RunService.RenderStepped:Connect(function(dt)
	if held and not held.Parent then
		held = nil
		refreshButtons()
	end
	if held then
		highlight.Parent = nil
		hover = nil
		sendT += dt
		if sendT >= Config.CARRY_SEND_RATE then
			sendT = 0
			local p = aimPoint()
			if p then
				carryEvent:FireServer("Aim", p)
			end
		end
		local target = dropTarget(held)
		local item = held:GetAttribute("Item")
		showGoal(if typeof(item) == "string" then item else nil, target ~= nil)
		local fine = target ~= nil or sackOut() or overDeck(held.Position)
		heldGlow.Adornee = held
		heldGlow.OutlineColor = if fine then Color3.new(1, 1, 1) else Color3.fromRGB(255, 50, 40)
		heldGlow.FillColor = heldGlow.OutlineColor
		heldGlow.OutlineTransparency = 0.6 * (0.5 + 0.5 * math.sin(os.clock() * 9))
		heldGlow.Parent = held
		if sackOut() and not target then
			target = "🎒 Into the sack"
		end
		hint.Text = target or (if typeof(item) == "string" then fuelTag(item) else "")
		hint.BackgroundColor3 = if target then Color3.fromRGB(230, 120, 40) else Color3.fromRGB(25, 25, 31)
		hint.Visible = true
		return
	end
	hint.BackgroundColor3 = Color3.fromRGB(25, 25, 31)
	goalBox.Parent = nil
	goalGlow.Parent = nil
	heldGlow.Parent = nil
	-- Not carrying: show what you can pick up (mouse only; phones tap).
	hover = nil
	if not HudBus.AutoAim() then
		local p = looseAt(UserInputService:GetMouseLocation())
		local root = rootOf()
		local reach = if sackOut() then Config.SACK_REACH else Config.CARRY_REACH + 2
		if p and root and p:GetAttribute("StolenBy") == nil and (p.Position - root.Position).Magnitude <= reach then
			hover = p
		end
	end
	if hover then
		highlight.Adornee = hover
		highlight.Parent = hover
		local item = hover:GetAttribute("Item")
		local cooked = Config.FOODS[hover:GetAttribute("Item") :: string]
		local verb = if hover:GetAttribute("Eat") ~= nil and cooked and cooked.Cooked then "Take:"
			elseif hover:GetAttribute("Eat") ~= nil then "Eat:" elseif hover:GetAttribute("Drink") ~= nil then "Drink:" else "Click:"
		hint.Text = `{if sackOut() then "🎒" else verb} {if typeof(item) == "string" then fuelTag(item) else ""}`
		hint.Visible = true
	else
		highlight.Parent = nil
		hint.Visible = os.clock() < popUntil
	end
end)
