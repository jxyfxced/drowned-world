--!strict
-- Tool hotbar (bottom-centre, brother A 2026-12-09: "things don't show up unless the item you're using is selected").
-- This bar is the "Hand" section (Config.ITEM_SECTIONS, ItemInfo.Section): Q Sack (grab things), 1 Net (always), 2 Floor
-- stack, 3 Rod (once you have a FishingRod), 4 your best weapon (always; icon follows player attribute "Weapon",
-- Weapon.client.luau swings it), 5 Axe, 6-9 Strong floor / Torch / Lantern / Wall stacks, 0 Food in your hand.
-- No Build button (brother A 2026-12-09): raft pieces are crafted items (Config.BUILD_PIECE_STACKS) and show here as a
-- stack with its count ("×6") only while you have one; holding a stack = build mode with that piece (RaftBuild.client).
-- Pick with the number key or a tap/click; the same key again puts the tool away. HudBus state "Tool" = "Hook" | "Rod" |
-- "Piece:<PieceType>" | nil. Hook.client, Fishing.client, RaftBuild.client and MobileHud follow it: only the selected
-- tool's hints and buttons show. Client only; the server still checks every hook, cast and build request.
-- Empty hand (brother A 2026-12-12, on a controller: "I can't even do it"): a ✋ slot at the bar's left end puts the
-- tool away (tap / click it; PC: the same number key again too); on a controller L1 / R1 step through it like a tool.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local HudBus = require(script.Parent:WaitForChild("HudBus"))
local CanAct = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("CanAct"))
local Icons = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Icons"))
local ItemInfo = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("ItemInfo"))
local ModelPreview = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("ModelPreview"))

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

local player = Players.LocalPlayer

type Tool = { Name: string, Icon: string, Label: string, Key: Enum.KeyCode, Needs: string?, Count: boolean? }
local TOOLS: { Tool } = {
	-- The Sack (99 Nights' slot 1): tap things to put them in, take them out to throw in the fire/shredder (Carry.client).
	{ Name = "Sack", Icon = "🎒", Label = "Sack", Key = Enum.KeyCode.Q, Count = true },
	{ Name = "Hook", Icon = "⚓", Label = "Net", Key = Enum.KeyCode.One }, -- the throw net (tool id stays "Hook")
	{ Name = "Rod", Icon = "🎣", Label = "Rod", Key = Enum.KeyCode.Three, Needs = "Item_FishingRod" },
	-- Your weapon is a plain slot named after it (brother A 2026-12-10: "it shouldn't be a fight thing, that should
	-- only be a button after a weapon is in hand"): pick it, then the big Hit button shows (MobileHud) / click swings.
	{ Name = "Weapon", Icon = "🍴", Label = "Butter Knife", Key = Enum.KeyCode.Four },
	-- The Axe (ChopService, Chop.client): chop palms for planks, break into buildings faster. Crafted (3 planks).
	{ Name = "Axe", Icon = "🪓", Label = "Axe", Key = Enum.KeyCode.Five, Needs = "Item_Axe" },
	-- Food in your hand (FoodService; brother A 2026-12-11): cooked meals and fish you took out of the backpack. Pick it,
	-- then click / the big button to eat one. Shows only while you hold food; icon = the food on top.
	-- (The Food slot, key 0, is added last below, so the bar reads Q 1 2 3 4 5 6 7 8 9 0.)
	-- The MISSING board is a Backpack thing now (Config.ITEM_SECTIONS): placed with the bag's 🔨, like decorations. Its
	-- old T slot fought the ping wheel over T.
}
-- Piece stacks in the "Hand" section (Config.ITEM_SECTIONS): the first takes key 2 (where the Build hammer was), the
-- next ones 6, 7, 8, 9 (3 Rod, 4 weapon, 5 Axe, 0 Food). Every other piece is a Backpack thing placed with the bag's 🔨.
local PIECE_KEYS = { Enum.KeyCode.Two, Enum.KeyCode.Six, Enum.KeyCode.Seven, Enum.KeyCode.Eight, Enum.KeyCode.Nine }
local handStacks = 0
for _, stack in Config.BUILD_PIECE_STACKS :: { { Piece: string, Item: string, Icon: string, Label: string } } do
	if ItemInfo.Section(stack.Item) == "Hand" and PIECE_KEYS[handStacks + 1] then
		handStacks += 1
		table.insert(TOOLS, if handStacks == 1 then 3 else #TOOLS + 1, {
			Name = `Piece:{stack.Piece}`,
			Icon = stack.Icon,
			Label = stack.Label,
			Key = PIECE_KEYS[handStacks],
			Needs = `Item_{stack.Item}`,
			Count = true,
		})
	end
end
table.insert(TOOLS, { Name = "Food", Icon = "🍲", Label = "Food", Key = Enum.KeyCode.Zero, Needs = "HandFoodCount", Count = true })
-- Shooters (Config.GUNS; Gun.client shoots, GunService decides): one slot, key -, shown once you own one. It shows the
-- shooter you hold (HudBus state "Gun"); tap it again for your next shooter, after the last one it goes away.
table.insert(TOOLS, { Name = "Gun", Icon = "🔱", Label = "Shooter", Key = Config.GUNS.Key })
local GUN_LIST = Config.GUNS.List :: { { Name: string, Title: string, Icon: string } }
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
-- The shooter you hold: the one picked before if you still have it, else your first.
local function pickGun(): string?
	local list = ownedGuns()
	local now = HudBus.GetState("Gun")
	if typeof(now) == "string" and table.find(list, now) then
		return now
	end
	return list[1]
end
local UiTheme = require(script.Parent:WaitForChild("UiTheme"))
local KeyHint = require(script.Parent:WaitForChild("KeyHint"))
local SLOT = 64
local GAP = 8
local DARK = Color3.fromRGB(25, 25, 31)
local GOLD = Color3.fromRGB(255, 210, 90)

local gui = Instance.new("ScreenGui")
gui.Name = "Toolbar"
gui.ResetOnSpawn = false
gui.DisplayOrder = 2
gui.Parent = player:WaitForChild("PlayerGui")

local bar = Instance.new("Frame")
bar.Name = "Hotbar"
bar.AnchorPoint = Vector2.new(0.5, 1)
bar.Position = UDim2.new(0.5, 0, 1, -12)
bar.Size = UDim2.fromOffset((#TOOLS + 1) * SLOT + #TOOLS * GAP, SLOT) -- + the ✋ empty-hand slot
bar.BackgroundTransparency = 1
bar.Parent = gui
local list = Instance.new("UIListLayout")
list.FillDirection = Enum.FillDirection.Horizontal
list.HorizontalAlignment = Enum.HorizontalAlignment.Center
list.Padding = UDim.new(0, GAP)
list.SortOrder = Enum.SortOrder.LayoutOrder
list.Parent = bar

-- Controller: the bumper pictures at the bar's two ends (L1 = last tool, R1 = next tool; PadMap.NORMAL). Hidden on
-- PC and phones, and then the list skips them.
for _, end_ in { { Pad = Enum.KeyCode.ButtonL1, Order = -1 }, { Pad = Enum.KeyCode.ButtonR1, Order = 1000 } } do
	local f = KeyHint.Chip(bar, nil, end_.Pad, 36, 14).Frame
	f.Size = UDim2.fromOffset(36, SLOT)
	f.LayoutOrder = end_.Order
end

type Slot = { tool: Tool, button: TextButton, stroke: UIStroke, count: TextLabel? }
local slots: { Slot } = {}

local function owned(tool: Tool): boolean
	if tool.Name == "Gun" then
		return #ownedGuns() > 0
	end
	if not tool.Needs then
		return true
	end
	local v = player:GetAttribute(tool.Needs)
	return typeof(v) == "number" and v >= 1
end

local function refresh()
	local current = HudBus.GetState("Tool")
	for i, slot in slots do
		local has = owned(slot.tool)
		slot.button.Visible = has
		if slot.count and slot.tool.Needs then
			local n = player:GetAttribute(slot.tool.Needs)
			slot.count.Text = `×{if typeof(n) == "number" then n else 0}`
		elseif slot.count and slot.tool.Name == "Sack" then
			local n = player:GetAttribute("SackCount")
			slot.count.Text = `{if typeof(n) == "number" then n else 0}/{(player:GetAttribute("SackMax") :: number?) or Config.SACK_SIZE}`
		end
		local on = current == slot.tool.Name
		-- See-through dark slots (brother A 2026-12-10, screenshots of the hits: "none of the UI has backgrounds"):
		-- the outlined picture does the talking; the one in your hand gets a gold ring and stands taller.
		slot.button.BackgroundColor3 = if on then Color3.fromRGB(255, 200, 60) else Color3.fromRGB(10, 12, 20)
		slot.button.BackgroundTransparency = if on then 0.55 else 0.7
		slot.stroke.Color = if on then Color3.fromRGB(255, 210, 70) else Color3.new(1, 1, 1)
		slot.stroke.Transparency = if on then 0 else 0.75
		slot.stroke.Thickness = if on then 4 else 2
		if slot.tool.Name == "Weapon" and not on and HudBus.GetState("EnemyNear") == true then
			slot.stroke.Color = Color3.fromRGB(255, 70, 60) -- an enemy is near: pick me
			slot.stroke.Transparency = 0
			slot.stroke.Thickness = 4
		end
		slot.button.Size = UDim2.fromOffset(SLOT, if on then SLOT + 8 else SLOT)
	end
end

local function selectTool(name: string?)
	if name ~= nil and not CanAct.Check(player) then
		return -- down or dead: no tool switching
	end
	if name == "Gun" then
		local list = ownedGuns()
		local now = pickGun()
		if HudBus.GetState("Tool") == "Gun" then
			-- the Gun slot again: your next shooter; after the last one, put away (and start from the first next time)
			local i = (now and table.find(list, now)) or #list
			if i < #list then
				HudBus.SetState("Gun", list[i + 1])
				return
			end
			HudBus.SetState("Gun", list[1])
			HudBus.SetState("Tool", nil)
			return
		end
		HudBus.SetState("Gun", now)
		HudBus.SetState("Tool", "Gun")
		return
	end
	if HudBus.GetState("Tool") == name then
		name = nil -- the same tool again puts it away
	end
	HudBus.SetState("Tool", name)
end

-- ✋ Empty hand: first in the bar; gold while your hands are empty, a tap puts the tool away.
local handButton = Instance.new("TextButton")
handButton.Name = "EmptyHand"
handButton.LayoutOrder = 0
handButton.Size = UDim2.fromOffset(SLOT, SLOT)
handButton.Text = ""
handButton.Parent = bar
do
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, 14)
	c.Parent = handButton
end
local handStroke = UiTheme.Outline(handButton, UiTheme.INK, 3)
UiTheme.Pressable(handButton)
do
	local icon = Instance.new("TextLabel")
	icon.Name = "Icon"
	icon.BackgroundTransparency = 1
	icon.Size = UDim2.new(1, 0, 0.62, 0)
	icon.Position = UDim2.fromOffset(0, 4)
	icon.TextScaled = true
	icon.Font = Enum.Font.GothamBold
	icon.Text = "✋"
	icon.Parent = handButton
	local word = Instance.new("TextLabel")
	word.BackgroundTransparency = 1
	word.AnchorPoint = Vector2.new(0, 1)
	word.Position = UDim2.new(0, 0, 1, -3)
	word.Size = UDim2.new(1, 0, 0, 16)
	word.Text = "Hand"
	word.Parent = handButton
	UiTheme.Word(word, 15)
end
handButton.Activated:Connect(function()
	HudBus.SetState("Tool", nil)
end)
local function refreshHand()
	local empty = HudBus.GetState("Tool") == nil
	handButton.BackgroundColor3 = if empty then Color3.fromRGB(255, 200, 60) else Color3.fromRGB(10, 12, 20)
	handButton.BackgroundTransparency = if empty then 0.55 else 0.7
	handStroke.Color = if empty then Color3.fromRGB(255, 210, 70) else Color3.new(1, 1, 1)
	handStroke.Transparency = if empty then 0 else 0.75
	handStroke.Thickness = if empty then 4 else 2
	handButton.Size = UDim2.fromOffset(SLOT, if empty then SLOT + 8 else SLOT)
end
refreshHand()

for i, tool in TOOLS do
	local button = Instance.new("TextButton")
	button.Name = tool.Name
	button.LayoutOrder = i
	button.Size = UDim2.fromOffset(SLOT, SLOT)
	button.BackgroundColor3 = DARK
	button.AutoButtonColor = true
	button.Text = ""
	button.Parent = bar
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, 12)
	c.Parent = button
	local stroke = UiTheme.Outline(button, UiTheme.INK, 3)
	UiTheme.Pressable(button)
	c.CornerRadius = UDim.new(0, 14)
	local icon = Instance.new("TextLabel")
	icon.Name = "Icon"
	icon.BackgroundTransparency = 1
	icon.Size = UDim2.new(1, 0, 0.62, 0)
	icon.Position = UDim2.fromOffset(0, 4)
	icon.TextScaled = true
	icon.Font = Enum.Font.GothamBold
	icon.Parent = button
	local initKey: string? = if tool.Name == "Hook" then "Net"
		elseif tool.Name == "Rod" then "FishingRod"
		elseif tool.Name == "Axe" then "Axe"
		elseif tool.Name:sub(1, 6) == "Piece:" then tool.Name:sub(7)
		else nil
	setSlotVisual(icon, initKey, tool.Icon)
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.AnchorPoint = Vector2.new(0, 1)
	label.Position = UDim2.new(0, 0, 1, -3)
	label.Size = UDim2.new(1, 0, 0, 16)
	label.Name = "Word"
	label.Text = tool.Label
	label.Parent = button
	UiTheme.Word(label, 15)
	label.TextScaled = true -- a long name ("Butter Knife") shrinks to fit; short ones stay 15
	local cap = Instance.new("UITextSizeConstraint")
	cap.MaxTextSize = 15
	cap.Parent = label
	-- The number key in the corner on PC only: a controller steps through the slots with the bumpers (their pictures sit
	-- at the bar's ends), a phone taps the slot (KeyHint).
	KeyHint.Chip(button, tool.Key, nil, 14, 12).Frame.Position = UDim2.fromOffset(4, 1)
	button.Activated:Connect(function()
		selectTool(tool.Name)
	end)
	-- Stack count, top right ("×6"): one stack per piece type, like the hits' hotbars.
	local count: TextLabel? = nil
	if tool.Count then
		local c = Instance.new("TextLabel")
		c.Name = "Count"
		c.BackgroundTransparency = 1
		c.AnchorPoint = Vector2.new(1, 0)
		c.Position = UDim2.new(1, -4, 0, 2)
		c.Size = UDim2.fromOffset(30, 14)
		c.TextXAlignment = Enum.TextXAlignment.Right
		c.Text = ""
		c.Parent = button
		UiTheme.Text(c, 14)
		c.TextColor3 = GOLD
		count = c
	end
	table.insert(slots, { tool = tool, button = button, stroke = stroke, count = count })
end

UserInputService.InputBegan:Connect(function(input, processed)
	if processed then
		return
	end
	for _, tool in TOOLS do
		if input.KeyCode == tool.Key and owned(tool) then
			selectTool(tool.Name)
			return
		end
	end
end)

-- Controllers (Gamepad.client): the bumpers step through ✋ empty hand and the tools you have.
local HAND = "" -- empty hand in the cycle
local function cycle(step: number)
	local list: { string } = { HAND }
	for _, tool in TOOLS do
		if tool.Name == "Gun" then
			for _, g in ownedGuns() do
				table.insert(list, "Gun|" .. g) -- each shooter is its own stop on the bumpers
			end
		elseif owned(tool) then
			table.insert(list, tool.Name)
		end
	end
	local now = HudBus.GetState("Tool")
	if now == "Gun" then
		now = "Gun|" .. tostring(HudBus.GetState("Gun"))
	end
	local i = table.find(list, if typeof(now) == "string" then now else HAND) or 1
	local pick = list[(i - 1 + step) % #list + 1]
	if pick:sub(1, 4) == "Gun|" then
		HudBus.SetState("Gun", pick:sub(5))
		pick = "Gun"
	end
	HudBus.SetState("Tool", if pick == HAND then nil else pick)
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

-- The Gun slot shows the shooter you hold (or your first one).
local function gunIcon()
	local name = pickGun()
	for _, g in GUN_LIST do
		if g.Name == name then
			for _, slot in slots do
				if slot.tool.Name == "Gun" then
					setSlotVisual(slot.button:FindFirstChild("Icon") :: TextLabel, g.Name, g.Icon)
					local word = slot.button:FindFirstChild("Word") :: TextLabel?
					if word then
						word.Text = g.Title
					end
				end
			end
		end
	end
end

HudBus.StateChanged:Connect(function(key: string)
	if key == "Tool" or key == "EnemyNear" then
		refresh()
		refreshHand()
	elseif key == "Gun" then
		gunIcon()
	end
end)
-- The Fight button shows the weapon you have now (its own picture or emoji; the starter spear is the trident).
local function weaponIcon()
	local name = player:GetAttribute("Weapon")
	local icon, title = "🍴", "Butter Knife"
	for _, w in Config.GEAR_WEAPONS :: { any } do
		if w.Name == name or (name == nil and w.Starter) then
			icon, title = w.Icon, if w.Name == "ButterKnife" then "Butter Knife" else w.Name
		end
	end
	for _, slot in slots do
		if slot.tool.Name == "Weapon" then
			local wKey = if typeof(name) == "string" then name else nil
			setSlotVisual(slot.button:FindFirstChild("Icon") :: TextLabel, wKey, icon)
			local word = slot.button:FindFirstChild("Word") :: TextLabel?
			if word then
				word.Text = title
			end
		end
	end
end
weaponIcon()

-- The Food slot shows the food on top of your hand.
local function foodIcon()
	local item = player:GetAttribute("HandFood")
	for _, slot in slots do
		if slot.tool.Name == "Food" and typeof(item) == "string" then
			local info = ItemInfo.Get(item)
			Icons.Put(slot.button:FindFirstChild("Icon") :: TextLabel, info.Icon, 0)
			local word = slot.button:FindFirstChild("Word") :: TextLabel?
			if word then
				word.Text = info.Title
			end
		end
	end
end
foodIcon()
gunIcon()

player.AttributeChanged:Connect(function(attribute)
	if attribute == "Weapon" then
		weaponIcon()
		return
	end
	if attribute == "HandFood" then
		foodIcon()
		return
	end
	-- A piece picked from the backpack's 🔨 Place (no hotbar slot): when the last one is down, back to the net.
	local tool = HudBus.GetState("Tool")
	if typeof(tool) == "string" and tool:sub(1, 6) == "Piece:" and attribute:sub(1, 5) == "Item_" then
		for _, stack in Config.BUILD_PIECE_STACKS :: { { Piece: string, Item: string } } do
			if tool == `Piece:{stack.Piece}` and attribute == `Item_{stack.Item}` and ((player:GetAttribute(attribute) :: number?) or 0) < 1 then
				HudBus.SetState("Tool", "Hook")
			end
		end
	end
	if attribute == "SackCount" then
		refresh()
		return
	end
	if attribute:sub(1, 5) == "Item_" then
		for _, g in GUN_LIST do
			if attribute == "Item_" .. g.Name then
				-- a shooter found / crafted / lost: the slot shows, hides or changes picture
				if HudBus.GetState("Tool") == "Gun" and #ownedGuns() == 0 then
					HudBus.SetState("Tool", "Hook")
				elseif HudBus.GetState("Gun") ~= pickGun() then
					HudBus.SetState("Gun", pickGun())
				end
				gunIcon()
				refresh()
				return
			end
		end
	end
	for _, tool in TOOLS do
		if tool.Needs == attribute then
			-- Ran out of what you hold (rod gone, last Floor placed): back to the hook.
			if HudBus.GetState("Tool") == tool.Name and not owned(tool) then
				HudBus.SetState("Tool", "Hook")
			end
			refresh()
			return
		end
	end
end)

-- New players start holding the hook: the first thing to do is catch planks.
HudBus.SetState("Tool", "Hook")
refresh()

-- Going down: the tool goes away (nothing in your hands until you are back up).
player:GetAttributeChangedSignal("Downed"):Connect(function()
	if player:GetAttribute("Downed") ~= nil and HudBus.GetState("Tool") ~= nil then
		HudBus.SetState("Tool", nil)
	end
end)
