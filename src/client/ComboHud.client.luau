--!strict
-- Combo pips (A-AI 2026-12-11; brother A: "combos depend on weapon in hand and controls only show combo if weapon is
-- in hand"). Only while the weapon is the tool in your hand: a small row floating over your head (the same on phone,
-- controller and PC, and never on top of the buttons) shows your weapon and its combo as pictures: one dot per hit,
-- then the weapon kind's finisher picture (Config.COMBOS Kinds[].Icon). Dots light up as the server counts your
-- landed hits (CombatFeelService "Hit" step); the finisher picture pops on the finisher. Hidden with empty hands,
-- another tool, in cutscenes. No loop: it changes only on events.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local HudBus = require(script.Parent:WaitForChild("HudBus"))
local UiTheme = require(script.Parent:WaitForChild("UiTheme"))
local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))

local player = Players.LocalPlayer
local remote = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("CombatFeel") :: RemoteEvent

type Kind = { Hits: number, Window: number, Icon: string }
local KINDS = (Config.COMBOS.Kinds :: any) :: { [string]: Kind }
local BY_WEAPON = (Config.COMBOS.ByWeapon :: any) :: { [string]: string }
local ICON_OF: { [string]: string } = {}
for _, w in (Config.GEAR_WEAPONS :: any) :: { { Name: string, Icon: string } } do
	ICON_OF[w.Name] = w.Icon
end

local GOLD = Color3.fromRGB(255, 205, 70)
local DIM = Color3.fromRGB(20, 22, 30)
local PIP, FIN, ICON = 20, 34, 28

local gui = Instance.new("BillboardGui")
gui.Name = "ComboHud"
gui.Size = UDim2.fromOffset(200, 40)
gui.StudsOffset = Vector3.new(0, 3.6, 0)
gui.AlwaysOnTop = true
gui.LightInfluence = 0
gui.ResetOnSpawn = false
gui.Enabled = false
gui.Parent = player:WaitForChild("PlayerGui")

local row = Instance.new("Frame")
row.Name = "Row"
row.Size = UDim2.fromScale(1, 1)
row.BackgroundTransparency = 1
row.Parent = gui
local list = Instance.new("UIListLayout")
list.FillDirection = Enum.FillDirection.Horizontal
list.HorizontalAlignment = Enum.HorizontalAlignment.Center
list.VerticalAlignment = Enum.VerticalAlignment.Center
list.Padding = UDim.new(0, 6)
list.SortOrder = Enum.SortOrder.LayoutOrder
list.Parent = row

local pips: { Frame } = {}
local finLabel: TextLabel? = nil
local shownKind: string? = nil
local shownWeapon: string? = nil
local token = 0

local function round(f: GuiObject)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0.5, 0)
	c.Parent = f
end

local function picture(text: string, size: number, order: number): TextLabel
	local l = Instance.new("TextLabel")
	l.Size = UDim2.fromOffset(size, size)
	l.BackgroundColor3 = DIM
	l.BackgroundTransparency = 0.45
	l.Text = text
	l.TextScaled = true
	l.LayoutOrder = order
	UiTheme.Text(l)
	round(l)
	local scale = Instance.new("UIScale")
	scale.Parent = l
	l.Parent = row
	return l
end

local function dimAll()
	for _, p in pips do
		p.BackgroundColor3 = DIM
		p.BackgroundTransparency = 0.35
		local s = p:FindFirstChildOfClass("UIStroke")
		if s then
			s.Transparency = 0.4
		end
	end
	if finLabel then
		finLabel.BackgroundColor3 = DIM
		finLabel.BackgroundTransparency = 0.45
	end
end

-- Builds the row for this weapon kind (dots for the hits before the finisher, then the finisher picture).
local function build(kindName: string, weapon: string)
	if kindName == shownKind and weapon == shownWeapon then
		return
	end
	shownKind, shownWeapon = kindName, weapon
	for _, c in row:GetChildren() do
		if c:IsA("GuiObject") then
			c:Destroy()
		end
	end
	table.clear(pips)
	finLabel = nil
	local kind = KINDS[kindName]
	picture(ICON_OF[weapon] or "⚔️", ICON, 0).BackgroundTransparency = 1
	for i = 1, kind.Hits - 1 do
		local p = Instance.new("Frame")
		p.Size = UDim2.fromOffset(PIP, PIP)
		p.LayoutOrder = i
		round(p)
		UiTheme.Outline(p, Color3.new(1, 1, 1), 2)
		local scale = Instance.new("UIScale")
		scale.Parent = p
		p.Parent = row
		pips[i] = p
	end
	finLabel = picture(kind.Icon, FIN, kind.Hits)
	dimAll()
end

local function pop(g: GuiObject, big: number)
	local scale = g:FindFirstChildOfClass("UIScale")
	if scale then
		scale.Scale = big
		TweenService:Create(scale, TweenInfo.new(0.25, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
	end
end

local function kindNow(): (string?, string?)
	if HudBus.GetState("Tool") ~= "Weapon" or player:GetAttribute("InCutscene") ~= nil then
		return nil, nil
	end
	local w = player:GetAttribute("Weapon")
	if typeof(w) ~= "string" then
		return nil, nil
	end
	local k = BY_WEAPON[w]
	return (if k and KINDS[k] then k else nil), w
end

local function refresh()
	local kindName, weapon = kindNow()
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	if not kindName or not weapon or not root then
		gui.Enabled = false
		token += 1
		dimAll()
		return
	end
	build(kindName, weapon)
	gui.Adornee = root
	gui.Enabled = true
end

-- A landed hit the server counted: light the dots up to that step; the finisher picture pops.
remote.OnClientEvent:Connect(function(kind: any, _at: any, step: any, fin: any)
	if kind ~= "Hit" or not gui.Enabled or typeof(step) ~= "number" or step < 1 or not shownKind then
		return
	end
	local k = KINDS[shownKind :: string]
	if not k then
		return
	end
	for i, p in pips do
		local on = i <= step
		p.BackgroundColor3 = if on then GOLD else DIM
		p.BackgroundTransparency = if on then 0 else 0.35
		local s = p:FindFirstChildOfClass("UIStroke")
		if s then
			s.Transparency = if on then 0 else 0.4
		end
		if i == step then
			pop(p, 1.5)
		end
	end
	if finLabel then
		if fin == true then
			finLabel.BackgroundColor3 = GOLD
			finLabel.BackgroundTransparency = 0
			pop(finLabel, 1.7)
		else
			finLabel.BackgroundColor3 = DIM
			finLabel.BackgroundTransparency = 0.45
		end
	end
	-- The combo ends when no hit lands in time (the server's window + its slack): back to dim.
	token += 1
	local my = token
	task.delay(k.Window + Config.COMBAT_FEEL.ComboSlack + (if fin == true then 0.3 else 0), function()
		if token == my then
			dimAll()
		end
	end)
end)

HudBus.StateChanged:Connect(function(key: string)
	if key == "Tool" then
		refresh()
	end
end)
player:GetAttributeChangedSignal("Weapon"):Connect(refresh)
player:GetAttributeChangedSignal("InCutscene"):Connect(refresh)
player.CharacterAdded:Connect(function(char: Model)
	char:WaitForChild("HumanoidRootPart", 10)
	refresh()
end)
refresh()
