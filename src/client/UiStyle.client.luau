--!strict
-- One look for every word in the game (A-AI 2026-12-09; brother A: "fix outline behind text labels and give a font
-- based on what's working", "stop adding background to labels, only in menus").
--   Font: Comic Neue bold italic, the slanted comic hand the big survival hits use ("Day 1", "Log", "classes").
--   Big titles keep LuckiestGuy (UiTheme.TITLE_FONT is mapped to it).
--   Floating labels in the world (BillboardGuis): no box behind the words; a black outline round the letters
--   instead of a rectangle round the label.
--   HUD labels marked with attribute "Plain" (HudBus / scripts) get the same treatment on screen.
-- Applied when a label appears (deferred, so the script that made it has set its own font first). Display only.

local Players = game:GetService("Players")

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")

local COMIC = Font.new("rbxasset://fonts/families/ComicNeueAngular.json", Enum.FontWeight.Bold, Enum.FontStyle.Italic)
local TITLE = Font.fromEnum(Enum.Font.LuckiestGuy)

-- Our old fonts -> the new ones. Anything else (Merriweather film cards, Code) stays as it is.
local BODY_FONTS: { [Enum.Font]: boolean } = {
	[Enum.Font.Gotham] = true,
	[Enum.Font.GothamMedium] = true,
	[Enum.Font.GothamBold] = true,
	[Enum.Font.GothamBlack] = true,
	[Enum.Font.SourceSans] = true,
	[Enum.Font.SourceSansBold] = true,
	[Enum.Font.SourceSansSemibold] = true,
	[Enum.Font.Arial] = true,
	[Enum.Font.ArialBold] = true,
	[Enum.Font.Legacy] = true,
}
local TITLE_FONTS: { [Enum.Font]: boolean } = {
	[Enum.Font.FredokaOne] = true,
	[Enum.Font.LuckiestGuy] = true,
	[Enum.Font.Bangers] = true,
}

-- Roblox's own screens (the chat window measures text with the old Font list) are left alone.
local SKIP_SCREENS: { [string]: boolean } = { Chat = true, BubbleChat = true, TouchGui = true, Freecam = true }
local function ours(inst: Instance): boolean
	local screen = inst:FindFirstAncestorWhichIsA("ScreenGui")
	return screen == nil or not SKIP_SCREENS[screen.Name]
end

local function fontOf(label: TextLabel | TextButton | TextBox)
	if not ours(label) then
		return
	end
	local ok, f = pcall(function()
		return label.Font
	end)
	if not ok then
		return
	end
	if BODY_FONTS[f] then
		label.FontFace = COMIC
	elseif TITLE_FONTS[f] then
		-- Small text in the round title font reads badly: only big titles keep it.
		label.FontFace = if label.TextSize >= 30 or (label.TextScaled and label.AbsoluteSize.Y >= 34) then TITLE else COMIC
	end
end

-- Words floating in the world: just the letters, outlined.
local function plain(label: TextLabel | TextButton)
	if label:IsA("TextButton") then
		return -- buttons keep their shape
	end
	label.BackgroundTransparency = 1
	for _, c in label:GetChildren() do
		if c:IsA("UIStroke") then
			c.ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual -- round the letters, not a box
			c.Color = Color3.new(0, 0, 0)
			c.Thickness = math.max(c.Thickness, 2)
		end
	end
	if not label:FindFirstChildOfClass("UIStroke") then
		label.TextStrokeColor3 = Color3.new(0, 0, 0)
		label.TextStrokeTransparency = 0
	end
end

-- A frame that only exists to put a box behind a label (a pill): make it see-through. Bars (a frame with a
-- frame inside, like a health bar) stay.
local function pill(frame: Frame)
	for _, c in frame:GetChildren() do
		if c:IsA("Frame") or c:IsA("ImageLabel") then
			return
		end
	end
	local hasText = frame:FindFirstChildWhichIsA("TextLabel") ~= nil
	if not hasText then
		return
	end
	frame.BackgroundTransparency = 1
	for _, c in frame:GetChildren() do
		if c:IsA("UIStroke") then
			c.Enabled = false
		elseif c:IsA("UIGradient") then
			c.Enabled = false
		end
	end
end

-- On-screen labels that are not menus (titles, hints, quest card, toasts): words only, no box
-- (brother A 2026-12-09: "stop adding background to labels, only in menus"). ScreenGui name -> object names.
local UNBOX: { [string]: { [string]: boolean } } = {
	LobbyHud = { Title = true, Goal = true },
	ObjectiveCard = { Card = true },
	RunGoals = { Bar = true },
	SaveNotice = { Toast = true },
	Rejoin = { Toast = true },
	Carry = { CarryHint = true },
	HUD = { DayCounter = true },
	-- "*": every text label sitting straight in that screen (the "V: hit the mimic" style hints)
	Iguana = { ["*"] = true },
	Mimic = { ["*"] = true },
	Boss = { ["*"] = true },
	HoodBoss = { ["*"] = true },
}
local function outlineText(label: TextLabel)
	label.BackgroundTransparency = 1
	local stroke = label:FindFirstChildOfClass("UIStroke")
	if stroke and stroke.ApplyStrokeMode == Enum.ApplyStrokeMode.Contextual then
		stroke.Color = Color3.new(0, 0, 0)
	else
		if stroke then
			stroke.Enabled = false
		end
		label.TextStrokeColor3 = Color3.new(0, 0, 0)
		label.TextStrokeTransparency = 0
	end
end
local function unbox(obj: GuiObject)
	local function strip()
		obj.BackgroundTransparency = 1
		for _, c in obj:GetChildren() do
			if c:IsA("UIStroke") and c.ApplyStrokeMode == Enum.ApplyStrokeMode.Border then
				c.Enabled = false
			elseif c:IsA("UIGradient") then
				c.Enabled = false
			elseif c:IsA("Frame") and c.Name == "Shine" then
				c.Visible = false -- UiTheme's gloss band
			end
		end
		if obj:IsA("TextLabel") then
			outlineText(obj)
		end
		for _, d in obj:GetDescendants() do
			if d:IsA("TextLabel") then
				outlineText(d)
			end
		end
	end
	strip()
	obj:GetPropertyChangedSignal("BackgroundTransparency"):Connect(function()
		if obj.BackgroundTransparency < 1 then
			strip()
		end
	end)
	obj.DescendantAdded:Connect(function(d)
		if d:IsA("TextLabel") then
			task.defer(outlineText, d)
		end
	end)
end
local unboxed: { [Instance]: boolean } = {}
local function maybeUnbox(inst: Instance)
	if unboxed[inst] or not inst:IsA("GuiObject") then
		return
	end
	local screen = inst:FindFirstAncestorWhichIsA("ScreenGui")
	local names = screen and UNBOX[screen.Name]
	if names and (names[inst.Name] or (names["*"] and inst:IsA("TextLabel") and inst.Parent == screen)) then
		unboxed[inst] = true
		unbox(inst)
	end
end

local function inWorldLabel(inst: Instance): boolean
	local bb = inst:FindFirstAncestorWhichIsA("BillboardGui")
	return bb ~= nil and bb:GetAttribute("KeepBox") ~= true
end

local function style(inst: Instance)
	maybeUnbox(inst)
	if inst:IsA("TextLabel") or inst:IsA("TextButton") or inst:IsA("TextBox") then
		fontOf(inst)
		if (inst:IsA("TextLabel") or inst:IsA("TextButton")) and (inWorldLabel(inst) or inst:GetAttribute("Plain") == true) then
			plain(inst)
		end
	elseif inst:IsA("Frame") and inWorldLabel(inst) then
		pill(inst)
	end
end

local function watch(root: Instance)
	for _, d in root:GetDescendants() do
		style(d)
	end
	root.DescendantAdded:Connect(function(d)
		if d:IsA("GuiObject") then
			task.defer(style, d) -- after the making script set its own font and colours
		end
	end)
end

watch(playerGui)
watch(workspace)
-- UiTheme and scripts that set fonts later (a label re-skinned when a panel opens) are caught by this pass too.
task.spawn(function()
	while true do
		task.wait(5)
		for _, d in playerGui:GetDescendants() do
			if d:IsA("TextLabel") or d:IsA("TextButton") or d:IsA("TextBox") then
				fontOf(d)
			end
		end
	end
end)
