--!strict
-- Tool hotbar (bottom-centre):
--   * Hidden completely while in the Dock lobby (InLobby == true) or cutscenes.
--   * Starts with 4 items: Hand (empty hand, not locked to a number key and movable anywhere), Sack, Net, Butter Knife.
--   * Numbered slots 1..9, 0 (10 slots) auto-fill with picked-up items/tools/weapons/build pieces as you progress.
--   * Drag a slot onto another slot (or right-click / long-press-drag) to reorder/move Hand or any item anywhere.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local HudBus = require(script.Parent:WaitForChild("HudBus"))
local CanAct = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("CanAct"))
local Icons = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Icons"))
local ItemInfo = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("ItemInfo"))
local ModelPreview = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("ModelPreview"))
local UiTheme = require(script.Parent:WaitForChild("UiTheme"))
local KeyHint = require(script.Parent:WaitForChild("KeyHint"))

local player = Players.LocalPlayer

local NUMBER_KEYS: { Enum.KeyCode } = {
	Enum.KeyCode.One,
	Enum.KeyCode.Two,
	Enum.KeyCode.Three,
	Enum.KeyCode.Four,
	Enum.KeyCode.Five,
	Enum.KeyCode.Six,
	Enum.KeyCode.Seven,
	Enum.KeyCode.Eight,
	Enum.KeyCode.Nine,
	Enum.KeyCode.Zero,
}
local MAX_NUMBERED_SLOTS = #NUMBER_KEYS

local BASE_SLOT = 60
local GAP = 6
local DARK = Color3.fromRGB(25, 25, 31)
local GOLD = Color3.fromRGB(255, 210, 90)

type Entry = {
	Id: string, -- "Hand" | "Sack" | "Hook" | "Weapon" | "Rod" | "Axe" | "Gun" | "Food" | "Piece:<Piece>" | "Item:<Name>"
	Icon: string,
	Label: string,
	ModelKey: string?,
	CountAttr: string?, -- e.g. "Item_Plank", "HandFoodCount", or "SackCount"
	IsHand: boolean?,
}

local GUN_LIST = Config.GUNS.List :: { { Name: string, Title: string, Icon: string } }
local PIECE_BY_ITEM: { [string]: { Piece: string, Icon: string, Label: string } } = {}
for _, stack in Config.BUILD_PIECE_STACKS :: { { Piece: string, Item: string, Icon: string, Label: string } } do
	PIECE_BY_ITEM[stack.Item] = { Piece = stack.Piece, Icon = stack.Icon, Label = stack.Label }
end

local function ownedGuns(): { string }
	local out = {}
	for _, g in GUN_LIST do
		local v = player:GetAttribute("Item_" .. g.Name)
		if typeof(v) == "number" and v >= 1 then
			table.insert(out, g.Name)
		end
	end
	return out
end

local function pickGun(): string?
	local list = ownedGuns()
	local now = HudBus.GetState("Gun")
	if typeof(now) == "string" and table.find(list, now) then
		return now
	end
	return list[1]
end

local function setSlotVisual(iconLbl: TextLabel, modelKey: string?, fallbackIcon: string)
	local oldVp = iconLbl:FindFirstChild("ModelPreview3D")
	if oldVp then
		oldVp:Destroy()
	end
	if modelKey and ModelPreview.Has(modelKey) then
		iconLbl.Text = ""
		local oldPic = iconLbl:FindFirstChild("Pic")
		if oldPic and oldPic:IsA("GuiObject") then
			oldPic.Visible = false
		end
		ModelPreview.Attach(iconLbl, modelKey, {
			Bg = Color3.fromRGB(34, 60, 88),
			StrokeColor = Color3.fromRGB(24, 22, 28),
			StrokeThickness = 2,
			CornerRadius = 8,
		})
	else
		Icons.Put(iconLbl, fallbackIcon, 0)
	end
end

-- Build ordered hotbar entries: starts with Hand, Sack, Net, Butter Knife; auto-fills with picked-up items up to 10 numbered slots (+ Hand).
local customOrder: { string } = { "Hand", "Sack", "Hook", "Weapon" }
local knownIds: { [string]: boolean } = { Hand = true, Sack = true, Hook = true, Weapon = true }

local function buildAvailableMap(): { [string]: Entry }
	local map: { [string]: Entry } = {}
	map.Hand = { Id = "Hand", Icon = "✋", Label = "Hand", IsHand = true }
	map.Sack = { Id = "Sack", Icon = "🎒", Label = "Sack", CountAttr = "SackCount" }
	map.Hook = { Id = "Hook", Icon = "⚓", Label = "Net", ModelKey = "Net" }

	local wName = player:GetAttribute("Weapon")
	local wIcon, wTitle = "🍴", "Butter Knife"
	for _, w in Config.GEAR_WEAPONS :: { any } do
		if w.Name == wName or (wName == nil and w.Starter) then
			wIcon, wTitle = w.Icon, if w.Name == "ButterKnife" then "Butter Knife" else w.Name
		end
	end
	map.Weapon = {
		Id = "Weapon",
		Icon = wIcon,
		Label = wTitle,
		ModelKey = if typeof(wName) == "string" then wName else nil,
	}

	if ((player:GetAttribute("Item_FishingRod") :: number?) or 0) >= 1 then
		map.Rod = { Id = "Rod", Icon = "🎣", Label = "Rod", ModelKey = "FishingRod", CountAttr = "Item_FishingRod" }
	end
	if ((player:GetAttribute("Item_Axe") :: number?) or 0) >= 1 then
		map.Axe = { Id = "Axe", Icon = "🪓", Label = "Axe", ModelKey = "Axe", CountAttr = "Item_Axe" }
	end
	if #ownedGuns() > 0 then
		local gName = pickGun()
		local gIcon, gTitle = "🔱", "Shooter"
		for _, g in GUN_LIST do
			if g.Name == gName then
				gIcon, gTitle = g.Icon, g.Title
			end
		end
		map.Gun = { Id = "Gun", Icon = gIcon, Label = gTitle, ModelKey = gName }
	end
	if ((player:GetAttribute("HandFoodCount") :: number?) or 0) >= 1 then
		local fItem = player:GetAttribute("HandFood")
		local fInfo = if typeof(fItem) == "string" then ItemInfo.Get(fItem) else nil
		map.Food = {
			Id = "Food",
			Icon = if fInfo then fInfo.Icon else "🍲",
			Label = if fInfo then fInfo.Title else "Food",
			CountAttr = "HandFoodCount",
		}
	end

	-- Auto-fill picked up build pieces and backpack items in deterministic order
	local itemAttrs: { string } = {}
	for attrName, attrVal in player:GetAttributes() do
		if attrName:sub(1, 5) == "Item_" and typeof(attrVal) == "number" and attrVal >= 1 then
			local itemName = attrName:sub(6)
			-- Skip items already represented by dedicated core slots or worn/hidden packs
			if itemName ~= "FishingRod" and itemName ~= "Axe" and itemName ~= "Coins" then
				local isGun = false
				for _, g in GUN_LIST do
					if g.Name == itemName then
						isGun = true
						break
					end
				end
				if not isGun then
					table.insert(itemAttrs, itemName)
				end
			end
		end
	end
	table.sort(itemAttrs)
	-- Only show placeable raft/station build pieces on the hotbar; keep materials (Plank, Scrap, etc.) and boats (JetSki, Dinghy, Airboat, SalvageSub) in the bag.
	local buildCats = (Config :: any).BUILD_CATEGORIES or {}
	local boats = (Config :: any).BOATS or {}
	local craftKind = (Config :: any).CRAFT_KIND or {}
	for _, itemName in itemAttrs do
		local stack = PIECE_BY_ITEM[itemName]
		if stack and not boats[itemName] and craftKind[itemName] ~= "Boats" and buildCats[stack.Piece] ~= "Boats" then
			local id = `Piece:{stack.Piece}`
			map[id] = {
				Id = id,
				Icon = stack.Icon,
				Label = stack.Label,
				ModelKey = stack.Piece,
				CountAttr = "Item_" .. itemName,
			}
		end
	end
	return map
end

local gui = Instance.new("ScreenGui")
gui.Name = "Toolbar"
gui.ResetOnSpawn = false
gui.DisplayOrder = 2
gui.Parent = player:WaitForChild("PlayerGui")

local bar = Instance.new("Frame")
bar.Name = "Hotbar"
bar.AnchorPoint = Vector2.new(0.5, 1)
bar.Position = UDim2.new(0.5, 0, 1, -12)
bar.Size = UDim2.fromOffset(4 * BASE_SLOT + 3 * GAP, BASE_SLOT)
bar.BackgroundTransparency = 1
bar.Parent = gui

local list = Instance.new("UIListLayout")
list.FillDirection = Enum.FillDirection.Horizontal
list.HorizontalAlignment = Enum.HorizontalAlignment.Center
list.VerticalAlignment = Enum.VerticalAlignment.Bottom
list.Padding = UDim.new(0, GAP)
list.SortOrder = Enum.SortOrder.LayoutOrder
list.Parent = bar

-- Controller bumper hints
for _, end_ in { { Pad = Enum.KeyCode.ButtonL1, Order = -1 }, { Pad = Enum.KeyCode.ButtonR1, Order = 1000 } } do
	local f = KeyHint.Chip(bar, nil, end_.Pad, 36, 14).Frame
	f.Size = UDim2.fromOffset(36, BASE_SLOT)
	f.LayoutOrder = end_.Order
end

local function onDock(): boolean
	local v = player:GetAttribute("InLobby")
	if v == nil then
		return Config.LOBBY.Enabled == true
	end
	return v == true
end

local function updateVisibility()
	local blocked = onDock() or player:GetAttribute("PanelOpen") == true or player:GetAttribute("InCutscene") ~= nil
	gui.Enabled = not blocked
end

local function selectEntry(id: string)
	if id == "Hand" then
		HudBus.SetState("Tool", nil)
		return
	end
	if not CanAct.Check(player) then
		return
	end
	if id == "Gun" then
		local glist = ownedGuns()
		local now = pickGun()
		if HudBus.GetState("Tool") == "Gun" then
			local i = (now and table.find(glist, now)) or #glist
			if i < #glist then
				HudBus.SetState("Gun", glist[i + 1])
				return
			end
			HudBus.SetState("Gun", glist[1])
			HudBus.SetState("Tool", nil)
			return
		end
		HudBus.SetState("Gun", now)
		HudBus.SetState("Tool", "Gun")
		return
	end
	if HudBus.GetState("Tool") == id then
		HudBus.SetState("Tool", nil)
	else
		HudBus.SetState("Tool", id)
	end
end

type RenderedSlot = {
	id: string,
	keyCode: Enum.KeyCode?,
	button: TextButton,
	stroke: UIStroke,
	orderIndex: number,
}
local rendered: { RenderedSlot } = {}

local function slotSizePx(slotCount: number): number
	local cam = workspace.CurrentCamera
	local vw = if cam then cam.ViewportSize.X else 1280
	local count = math.max(1, slotCount)
	local maxW = vw - 24
	local fit = math.floor((maxW - (count - 1) * GAP) / count)
	return math.clamp(fit, 42, BASE_SLOT)
end

local function swapOrder(idA: string, idB: string)
	if idA == idB then
		return
	end
	local ia = table.find(customOrder, idA)
	local ib = table.find(customOrder, idB)
	if ia and ib then
		customOrder[ia], customOrder[ib] = customOrder[ib], customOrder[ia]
	end
end

local rebuildPending = false
local function rebuildBar()
	rebuildPending = false
	for _, s in rendered do
		s.button:Destroy()
	end
	table.clear(rendered)

	local avail = buildAvailableMap()
	-- Prune missing items (except core starters) & append newly picked up items up to 10 numbered slots (+ Hand)
	local numberedCount = 0
	local nextOrder: { string } = {}
	for _, id in customOrder do
		if avail[id] then
			if id == "Hand" then
				table.insert(nextOrder, id)
			elseif numberedCount < MAX_NUMBERED_SLOTS then
				numberedCount += 1
				table.insert(nextOrder, id)
			end
		else
			knownIds[id] = nil
		end
	end
	-- Add any newly gained items that aren't in customOrder yet
	local newIds: { string } = {}
	for id in avail do
		if not knownIds[id] then
			table.insert(newIds, id)
		end
	end
	table.sort(newIds)
	for _, id in newIds do
		if numberedCount < MAX_NUMBERED_SLOTS then
			numberedCount += 1
			knownIds[id] = true
			table.insert(nextOrder, id)
		end
	end
	customOrder = nextOrder

	local slotPx = slotSizePx(#customOrder)
	bar.Size = UDim2.fromOffset(#customOrder * slotPx + math.max(0, #customOrder - 1) * GAP, slotPx + 10)

	local keyCursor = 0
	local current = HudBus.GetState("Tool")
	if typeof(current) == "string" and not avail[current] then
		current = if avail.Hook then "Hook" else nil
		HudBus.SetState("Tool", current)
	end
	for idx, id in customOrder do
		local entry = avail[id]
		local keyCode: Enum.KeyCode? = nil
		if not entry.IsHand then
			keyCursor += 1
			keyCode = NUMBER_KEYS[keyCursor]
		end

		local button = Instance.new("TextButton")
		button.Name = id
		button.LayoutOrder = idx
		button.BackgroundColor3 = DARK
		button.AutoButtonColor = true
		button.Text = ""
		button.Parent = bar

		local c = Instance.new("UICorner")
		c.CornerRadius = UDim.new(0, 12)
		c.Parent = button
		local stroke = UiTheme.Outline(button, UiTheme.INK, 3)
		UiTheme.Pressable(button)

		local icon = Instance.new("TextLabel")
		icon.Name = "Icon"
		icon.BackgroundTransparency = 1
		icon.Size = UDim2.new(1, 0, 0.62, 0)
		icon.Position = UDim2.fromOffset(0, 4)
		icon.TextScaled = true
		icon.Font = Enum.Font.GothamBold
		icon.Parent = button
		setSlotVisual(icon, entry.ModelKey, entry.Icon)

		local label = Instance.new("TextLabel")
		label.Name = "Word"
		label.BackgroundTransparency = 1
		label.AnchorPoint = Vector2.new(0, 1)
		label.Size = UDim2.new(1, -4, 0, 15)
		label.Position = UDim2.new(0, 2, 1, -2)
		label.Text = entry.Label
		label.TextTruncate = Enum.TextTruncate.AtEnd
		label.Parent = button
		UiTheme.Word(label, 14)
		label.TextScaled = true
		local cap = Instance.new("UITextSizeConstraint")
		cap.MaxTextSize = 14
		cap.MinTextSize = 8
		cap.Parent = label

		if keyCode then
			KeyHint.Chip(button, keyCode, nil, 14, 11).Frame.Position = UDim2.fromOffset(3, 1)
		end

		if entry.CountAttr then
			local countLbl = Instance.new("TextLabel")
			countLbl.Name = "Count"
			countLbl.BackgroundTransparency = 1
			countLbl.AnchorPoint = Vector2.new(1, 0)
			countLbl.Position = UDim2.new(1, -4, 0, 2)
			countLbl.Size = UDim2.fromOffset(0, 14)
			countLbl.AutomaticSize = Enum.AutomaticSize.X
			countLbl.TextXAlignment = Enum.TextXAlignment.Right
			countLbl.ZIndex = 3
			if entry.CountAttr == "SackCount" then
				local n = player:GetAttribute("SackCount")
				countLbl.Text = `{if typeof(n) == "number" then n else 0}/{(player:GetAttribute("SackMax") :: number?) or Config.SACK_SIZE}`
			else
				local n = player:GetAttribute(entry.CountAttr)
				countLbl.Text = `×{if typeof(n) == "number" then n else 0}`
			end
			countLbl.Parent = button
			UiTheme.Text(countLbl, if slotPx < 50 then 11 else 13)
			countLbl.TextColor3 = GOLD
		end

		local on = if entry.IsHand then current == nil else current == id
		button.BackgroundColor3 = if on then Color3.fromRGB(255, 200, 60) else Color3.fromRGB(10, 12, 20)
		button.BackgroundTransparency = if on then 0.55 else 0.7
		stroke.Color = if on then Color3.fromRGB(255, 210, 70) else Color3.new(1, 1, 1)
		stroke.Transparency = if on then 0 else 0.75
		stroke.Thickness = if on then 4 else 2
		if id == "Weapon" and not on and HudBus.GetState("EnemyNear") == true then
			stroke.Color = Color3.fromRGB(255, 70, 60)
			stroke.Transparency = 0
			stroke.Thickness = 4
		end
		button.Size = UDim2.fromOffset(slotPx, if on then slotPx + 6 else slotPx)

		-- Drag horizontally across another slot to reorder (lets players put Hand or any item anywhere)
		local dragStartPos: Vector2? = nil
		local didDrag = false
		button.InputBegan:Connect(function(input)
			if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
				dragStartPos = Vector2.new(input.Position.X, input.Position.Y)
				didDrag = false
			end
		end)
		button.InputChanged:Connect(function(input)
			if dragStartPos and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
				if (Vector2.new(input.Position.X, input.Position.Y) - dragStartPos).Magnitude > 18 then
					didDrag = true
				end
			end
		end)
		button.InputEnded:Connect(function(input)
			if dragStartPos and (input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch) then
				local endPos = Vector2.new(input.Position.X, input.Position.Y)
				if didDrag then
					for _, other in rendered do
						if other.id ~= id then
							local p = other.button.AbsolutePosition
							local sz = other.button.AbsoluteSize
							if endPos.X >= p.X and endPos.X <= p.X + sz.X and endPos.Y >= p.Y - 20 and endPos.Y <= p.Y + sz.Y + 20 then
								swapOrder(id, other.id)
								rebuildBar()
								break
							end
						end
					end
				end
				dragStartPos = nil
			end
		end)
		button.Activated:Connect(function()
			if not didDrag then
				selectEntry(id)
			end
			didDrag = false
		end)

		table.insert(rendered, { id = id, keyCode = keyCode, button = button, stroke = stroke, orderIndex = idx })
	end
end

local function scheduleRebuild()
	if not rebuildPending then
		rebuildPending = true
		task.defer(rebuildBar)
	end
end

UserInputService.InputBegan:Connect(function(input, processed)
	if processed or not gui.Enabled then
		return
	end
	for _, slot in rendered do
		if slot.keyCode and input.KeyCode == slot.keyCode then
			selectEntry(slot.id)
			return
		end
	end
end)

local function cycle(step: number)
	local ids: { string } = {}
	for _, slot in rendered do
		if slot.id == "Gun" then
			for _, g in ownedGuns() do
				table.insert(ids, "Gun|" .. g)
			end
		else
			table.insert(ids, slot.id)
		end
	end
	if #ids == 0 then
		return
	end
	local now = HudBus.GetState("Tool")
	local curKey = if now == nil then "Hand" elseif now == "Gun" then "Gun|" .. tostring(HudBus.GetState("Gun")) else tostring(now)
	local i = table.find(ids, curKey) or 1
	local pick = ids[(i - 1 + step) % #ids + 1]
	if pick:sub(1, 4) == "Gun|" then
		HudBus.SetState("Gun", pick:sub(5))
		HudBus.SetState("Tool", "Gun")
	elseif pick == "Hand" then
		HudBus.SetState("Tool", nil)
	else
		HudBus.SetState("Tool", pick)
	end
end
HudBus.RegisterAction("ToolNext", function(down: boolean)
	if down then
		cycle(1)
	end
end)
HudBus.RegisterAction("ToolPrev", function(down: boolean)
	if down then
		cycle(-1)
	end
end)

HudBus.StateChanged:Connect(function(key: string)
	if key == "Tool" or key == "EnemyNear" or key == "Gun" then
		scheduleRebuild()
	end
end)

player.AttributeChanged:Connect(function(attribute)
	if attribute == "InLobby" or attribute == "PanelOpen" or attribute == "InCutscene" then
		updateVisibility()
		return
	end
	if attribute == "HandFoodCount" then
		if HudBus.GetState("Tool") == "Food" and ((player:GetAttribute("HandFoodCount") :: number?) or 0) < 1 then
			HudBus.SetState("Tool", "Hook")
		end
		scheduleRebuild()
		return
	end
	if attribute == "Weapon" or attribute == "HandFood" or attribute == "SackCount" or attribute == "SackMax" then
		scheduleRebuild()
		return
	end
	if attribute:sub(1, 5) == "Item_" then
		local itemName = attribute:sub(6)
		local count = (player:GetAttribute(attribute) :: number?) or 0
		local tool = HudBus.GetState("Tool")
		if typeof(tool) == "string" and count < 1 then
			if (tool == "Rod" and itemName == "FishingRod") or (tool == "Axe" and itemName == "Axe") then
				HudBus.SetState("Tool", "Hook")
			elseif tool == "Gun" and #ownedGuns() == 0 then
				HudBus.SetState("Tool", "Hook")
			elseif tool == "Item:" .. itemName then
				HudBus.SetState("Tool", "Hook")
			elseif tool:sub(1, 6) == "Piece:" then
				local st = PIECE_BY_ITEM[itemName]
				if st and tool == `Piece:{st.Piece}` then
					HudBus.SetState("Tool", "Hook")
				end
			end
		end
		if tool == "Gun" and HudBus.GetState("Gun") == itemName and count < 1 and #ownedGuns() > 0 then
			HudBus.SetState("Gun", pickGun())
		end
		scheduleRebuild()
	end
end)

local camViewportConn: RBXScriptConnection? = nil
local function watchCamera()
	if camViewportConn then
		camViewportConn:Disconnect()
		camViewportConn = nil
	end
	if workspace.CurrentCamera then
		camViewportConn = workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(scheduleRebuild)
	end
end
watchCamera()
workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(watchCamera)

-- Start with Net selected (or Hand); hidden while in Lobby
HudBus.SetState("Tool", "Hook")
updateVisibility()
rebuildBar()

player:GetAttributeChangedSignal("Downed"):Connect(function()
	if player:GetAttribute("Downed") ~= nil and HudBus.GetState("Tool") ~= nil then
		HudBus.SetState("Tool", nil)
	end
end)
