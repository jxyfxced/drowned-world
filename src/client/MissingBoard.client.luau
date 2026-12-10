--!strict
-- MISSING board (A-AI 2026-12-09; brother A's 99 Nights screenshots: a "Missing kid locations" board at camp, found
-- kids in colour, the rest scribbled out, a red "!" when there is news). Ours: the townspeople the wave left behind.
-- The board stands behind the campfire (SupplyBenchService, tag "MissingBoard", attribute RaftName). Raft attributes
-- from CampService: "Missing" = "Name:Place,..." and "Met_<Name>" = true once the crew found them.
--   in the world: three posters on the board; a red "!" when someone was found since you last looked
--   prompt "Look": the posters big on screen, each with where they were last seen (place icon + name)
-- Display only: the server decides who is found.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Places = require(Shared:WaitForChild("Places"))
local UiTheme = require(script.Parent:WaitForChild("UiTheme"))

local player = Players.LocalPlayer
local rafts = workspace:WaitForChild("Rafts")

local RED = Color3.fromRGB(215, 30, 30)
local GREEN = Color3.fromRGB(40, 170, 70)
local PAPER = Color3.fromRGB(245, 243, 236)
local INK = Color3.fromRGB(25, 20, 18)

local seen: { [string]: boolean } = {} -- people this player saw on the board as FOUND

type Person = { name: string, place: string, found: boolean, saved: boolean? }

local function helperLook(name: string): any
	for _, h in Config.CAMP.Helpers do
		if h.Name == name then
			return h
		end
	end
	return nil
end

local function placeOf(name: string): any
	for _, e in Places.List() do
		if e.Name == name then
			return e
		end
	end
	return nil
end

local function peopleOf(raft: Instance?): { Person }
	local list = {}
	local text = raft and raft:GetAttribute("Missing")
	if typeof(text) ~= "string" then
		return list
	end
	for _, pair in string.split(text, ",") do
		local who, place = string.match(pair, "^(.-):(.*)$")
		if who and who ~= "" then
			local key = string.gsub(who, "[^%w_]", "")
			local saved = place == "Raft" or (raft :: Instance):GetAttribute("Saved_" .. key) == true
			table.insert(list, { name = who, place = place or "", found = saved or (raft :: Instance):GetAttribute("Met_" .. key) == true, saved = saved })
		end
	end
	return list
end

local function myRaft(): Instance?
	local leaderId = player:GetAttribute("CrewLeaderId")
	return (if typeof(leaderId) == "number" then rafts:FindFirstChild(`Raft_{leaderId}`) else nil)
		or rafts:FindFirstChild(`Raft_{player.UserId}`)
end

local function box(parent: Instance, name: string, pos: UDim2, size: UDim2, color: Color3, z: number?): Frame
	local f = Instance.new("Frame")
	f.Name = name
	f.Position = pos
	f.Size = size
	f.BackgroundColor3 = color
	f.BorderSizePixel = 0
	f.ZIndex = z or 1
	f.Parent = parent
	return f
end

local function label(parent: Instance, text: string, pos: UDim2, size: UDim2, color: Color3, font: Enum.Font?, z: number?): TextLabel
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.Position = pos
	l.Size = size
	l.Text = text
	l.TextScaled = true
	l.Font = font or Enum.Font.GothamBlack
	l.TextColor3 = color
	l.ZIndex = z or 2
	l.Parent = parent
	return l
end

-- A blocky townsperson portrait in their own colours (hat, face, shirt).
local function portrait(parent: Instance, look: any)
	local skin = look and look.Skin or Color3.fromRGB(230, 190, 150)
	local shirt = look and look.Shirt or Color3.fromRGB(90, 140, 200)
	local hat = look and look.HatColor or Color3.fromRGB(200, 60, 50)
	local body = box(parent, "Shirt", UDim2.fromScale(0.18, 0.56), UDim2.fromScale(0.64, 0.44), shirt, 2)
	Instance.new("UICorner", body).CornerRadius = UDim.new(0.12, 0)
	local head = box(parent, "Head", UDim2.fromScale(0.27, 0.12), UDim2.fromScale(0.46, 0.44), skin, 3)
	Instance.new("UICorner", head).CornerRadius = UDim.new(0.2, 0)
	box(head, "EyeL", UDim2.fromScale(0.24, 0.42), UDim2.fromScale(0.12, 0.14), INK, 4)
	box(head, "EyeR", UDim2.fromScale(0.64, 0.42), UDim2.fromScale(0.12, 0.14), INK, 4)
	box(head, "Mouth", UDim2.fromScale(0.34, 0.7), UDim2.fromScale(0.32, 0.07), INK, 4)
	local cap = box(parent, "Hat", UDim2.fromScale(0.22, 0.02), UDim2.fromScale(0.56, 0.16), hat, 4)
	Instance.new("UICorner", cap).CornerRadius = UDim.new(0.3, 0)
end

-- Black marker scribble over a missing person's picture (like the hit's crossed-out posters).
local function scribble(parent: Instance)
	-- Rotated frames are not clipped, so a dark pad covers the picture and the strokes stay inside it.
	local pad = box(parent, "ScribblePad", UDim2.fromScale(0.04, 0.04), UDim2.fromScale(0.92, 0.92), INK, 5)
	pad.BackgroundTransparency = 0.25
	Instance.new("UICorner", pad).CornerRadius = UDim.new(0.2, 0)
	for i = 1, 8 do
		local s = box(parent, "Scribble", UDim2.fromScale(0.5, 0.1 + i * 0.09), UDim2.fromScale(0.86, 0.11), INK, 6)
		s.AnchorPoint = Vector2.new(0.5, 0.5)
		s.Rotation = if i % 2 == 0 then 14 else -12
		s.BackgroundTransparency = 0
		Instance.new("UICorner", s).CornerRadius = UDim.new(0.5, 0)
	end
end

-- One poster: big = the on-screen view (adds "Last seen").
local PIN_COLORS = { Color3.fromRGB(230, 50, 50), Color3.fromRGB(40, 120, 230), Color3.fromRGB(250, 200, 40), Color3.fromRGB(60, 180, 80) }
local pinN = 0

-- A push pin: a round coloured head with a white shine and a little shadow.
local function pin(parent: Instance, pos: UDim2, size: number)
	pinN += 1
	local shadow = box(parent, "PinShadow", pos + UDim2.fromScale(0.012, 0.02), UDim2.fromScale(size, size), Color3.fromRGB(40, 25, 15), 6)
	shadow.AnchorPoint = Vector2.new(0.5, 0.5)
	shadow.SizeConstraint = Enum.SizeConstraint.RelativeXX
	shadow.BackgroundTransparency = 0.55
	Instance.new("UICorner", shadow).CornerRadius = UDim.new(0.5, 0)
	local head = box(parent, "Pin", pos, UDim2.fromScale(size, size), PIN_COLORS[(pinN - 1) % #PIN_COLORS + 1], 7)
	head.AnchorPoint = Vector2.new(0.5, 0.5)
	head.SizeConstraint = Enum.SizeConstraint.RelativeXX
	Instance.new("UICorner", head).CornerRadius = UDim.new(0.5, 0)
	local shine = box(head, "Shine", UDim2.fromScale(0.22, 0.18), UDim2.fromScale(0.3, 0.3), Color3.new(1, 1, 1), 8)
	shine.BackgroundTransparency = 0.25
	Instance.new("UICorner", shine).CornerRadius = UDim.new(0.5, 0)
end

-- Cork: a warm tan board with darker speckles (the same spots every time).
local function cork(parent: Instance)
	local back = box(parent, "Cork", UDim2.fromScale(0, 0), UDim2.fromScale(1, 1), Color3.fromRGB(196, 146, 92), 0)
	local rng = Random.new(42)
	for _ = 1, 70 do
		local s = rng:NextNumber(0.006, 0.016)
		local dot = box(back, "Speck", UDim2.fromScale(rng:NextNumber(0.01, 0.98), rng:NextNumber(0.01, 0.97)), UDim2.fromScale(s, s), Color3.fromRGB(150, 100, 58), 0)
		dot.SizeConstraint = Enum.SizeConstraint.RelativeXX
		dot.BackgroundTransparency = rng:NextNumber(0.2, 0.6)
		Instance.new("UICorner", dot).CornerRadius = UDim.new(0.5, 0)
	end
end

local function poster(parent: Instance, person: Person, pos: UDim2, size: UDim2, tilt: number, big: boolean): Frame
	-- A soft shadow behind the paper, as if it stands off the cork a little.
	local drop = box(parent, "PosterShadow", pos + UDim2.fromScale(0.008, 0.018), size, Color3.fromRGB(70, 45, 25), 0)
	drop.Rotation = tilt
	drop.BackgroundTransparency = 0.6
	local paper = box(parent, "Poster_" .. person.name, pos, size, PAPER, 1)
	paper.Rotation = tilt
	paper.ClipsDescendants = false
	pin(paper, UDim2.fromScale(0.5, 0.035), if big then 0.09 else 0.12)
	local stroke = Instance.new("UIStroke")
	stroke.Color = Color3.fromRGB(60, 40, 25)
	stroke.Thickness = if big then 3 else 1
	stroke.Parent = paper
	label(paper, if person.saved then "SAVED!" elseif person.found then "FOUND!" else "MISSING", UDim2.fromScale(0.04, 0.02), UDim2.fromScale(0.92, 0.15), if person.found then GREEN else RED, Enum.Font.GothamBlack, 3)
	local pic = box(paper, "Picture", UDim2.fromScale(0.1, 0.18), UDim2.fromScale(0.8, 0.52), Color3.fromRGB(205, 225, 240), 1)
	pic.ClipsDescendants = true
	portrait(pic, helperLook(person.name))
	if not person.found then
		scribble(pic)
	end
	label(paper, person.name, UDim2.fromScale(0.04, 0.72), UDim2.fromScale(0.92, 0.12), INK, Enum.Font.GothamBold, 3)
	local entry = placeOf(person.place)
	local where = if entry and Places.MissingKnown(myRaft(), person.place) then `{entry.Icon} {entry.Title}` else "???"
	label(paper, if person.saved then "✅ On your raft!" elseif person.found then "🆘 Help them!" else `Last seen: {where}`, UDim2.fromScale(0.04, 0.85), UDim2.fromScale(0.92, 0.12), if person.found then GREEN else Color3.fromRGB(90, 70, 60), Enum.Font.GothamBold, 3)
	return paper
end

local TILTS = { -4, 2, -2, 3 }

-- The board in the world --------------------------------------------------------------------------------------

local function paintBoard(board: BasePart, gui: SurfaceGui)
	gui:ClearAllChildren()
	pinN = 0
	cork(gui)
	local raft = rafts:FindFirstChild(tostring(board:GetAttribute("RaftName")))
	local people = peopleOf(raft)
	-- The heading: a strip of white paper pinned at both ends.
	local strip = box(gui, "Heading", UDim2.fromScale(0.22, 0.03), UDim2.fromScale(0.56, 0.16), Color3.fromRGB(250, 248, 240), 1)
	strip.Rotation = -1
	label(strip, "MISSING PEOPLE", UDim2.fromScale(0.04, 0.08), UDim2.fromScale(0.92, 0.84), RED, Enum.Font.FredokaOne, 2)
	pin(strip, UDim2.fromScale(0.03, 0.5), 0.05)
	pin(strip, UDim2.fromScale(0.97, 0.5), 0.05)
	local n = math.max(1, #people)
	local news = false
	for i, person in people do
		local w = 0.84 / n
		poster(gui, person, UDim2.fromScale(0.08 + (i - 1) * w + w * 0.08, 0.24), UDim2.fromScale(w * 0.84, 0.7), TILTS[i] or 0, false)
		if person.found and not seen[person.name] and raft == myRaft() then
			news = true
		end
	end
	if #people == 0 then
		label(gui, "...", UDim2.fromScale(0.3, 0.4), UDim2.fromScale(0.4, 0.3), Color3.fromRGB(255, 245, 225), nil, 2)
	end
	if news then -- a red "!" bubble: someone new was found
		local bang = Instance.new("TextLabel")
		bang.Name = "News"
		bang.AnchorPoint = Vector2.new(0.5, 0.5)
		bang.Position = UDim2.fromScale(0.08, 0.2)
		bang.Size = UDim2.fromScale(0.3, 0.3)
		bang.SizeConstraint = Enum.SizeConstraint.RelativeYY
		bang.BackgroundColor3 = RED
		bang.Text = "!"
		bang.TextScaled = true
		bang.Font = Enum.Font.GothamBlack
		bang.TextColor3 = Color3.new(1, 1, 1)
		bang.ZIndex = 10
		bang.Parent = gui
		Instance.new("UICorner", bang).CornerRadius = UDim.new(0.5, 0)
		local st = Instance.new("UIStroke")
		st.Thickness = 3
		st.Color = Color3.new(1, 1, 1)
		st.Parent = bang
	end
end

local boards: { [BasePart]: SurfaceGui } = {}

local function hookBoard(board: Instance)
	if not board:IsA("BasePart") or boards[board] then
		return
	end
	local gui = Instance.new("SurfaceGui")
	gui.Name = "MissingPosters"
	gui.Face = Enum.NormalId.Front
	gui.PixelsPerStud = 60
	gui.LightInfluence = 0.3
	gui.Adornee = board
	gui.Parent = player:WaitForChild("PlayerGui")
	boards[board] = gui
	paintBoard(board, gui)
	local raft = rafts:FindFirstChild(tostring(board:GetAttribute("RaftName")))
	-- The raft's board shows once the crew found it out in the world (raft "BoardFound"); the found one always shows.
	local function shown()
		gui.Enabled = board:GetAttribute("Find") == true or (raft ~= nil and raft:GetAttribute("BoardFound") == true)
	end
	shown()
	if raft then
		raft.AttributeChanged:Connect(function(attr)
			if attr == "Missing" or attr:sub(1, 4) == "Met_" or attr:sub(1, 6) == "Saved_" then
				paintBoard(board, gui)
			elseif attr == "BoardFound" then
				shown()
			end
		end)
	end
	board.AncestryChanged:Connect(function()
		if not board:IsDescendantOf(workspace) and boards[board] then
			boards[board]:Destroy()
			boards[board] = nil
		end
	end)
end

for _, b in CollectionService:GetTagged("MissingBoard") do
	task.spawn(hookBoard, b)
end
CollectionService:GetInstanceAddedSignal("MissingBoard"):Connect(hookBoard)

-- The big view (prompt "Look") ------------------------------------------------------------------------------

local screen = Instance.new("ScreenGui")
screen.Name = "MissingView"
screen.ResetOnSpawn = false
screen.IgnoreGuiInset = true
screen.DisplayOrder = 30
screen.Enabled = false
screen.Parent = player:WaitForChild("PlayerGui")

local dim = Instance.new("TextButton")
dim.Name = "Dim"
dim.Size = UDim2.fromScale(1, 1)
dim.BackgroundColor3 = Color3.new(0, 0, 0)
dim.BackgroundTransparency = 0.35
dim.Text = ""
dim.AutoButtonColor = false
dim.Parent = screen

local boardFrame = box(screen, "Board", UDim2.fromScale(0.5, 0.5), UDim2.fromScale(0.86, 0.72), Color3.fromRGB(196, 146, 92), 1)
boardFrame.AnchorPoint = Vector2.new(0.5, 0.5)
Instance.new("UICorner", boardFrame).CornerRadius = UDim.new(0, 10)
UiTheme.Outline(boardFrame, Color3.fromRGB(92, 58, 32), 12) -- a thick wooden frame round the cork
local aspect = Instance.new("UIAspectRatioConstraint")
aspect.AspectRatio = 1.9
aspect.Parent = boardFrame

local closeButton = Instance.new("TextButton")
closeButton.Name = "Close"
closeButton.AnchorPoint = Vector2.new(0.5, 0.5)
closeButton.Position = UDim2.fromScale(0.97, 0.04)
closeButton.Size = UDim2.fromScale(0.15, 0.15)
closeButton.SizeConstraint = Enum.SizeConstraint.RelativeYY
closeButton.Text = "X"
closeButton.TextScaled = true
closeButton.Font = Enum.Font.GothamBlack
closeButton.TextColor3 = Color3.new(1, 1, 1)
closeButton.BackgroundColor3 = RED
closeButton.ZIndex = 20
closeButton.Parent = boardFrame
Instance.new("UICorner", closeButton).CornerRadius = UDim.new(0.25, 0)

local content = box(boardFrame, "Content", UDim2.fromScale(0, 0), UDim2.fromScale(1, 1), Color3.new(), 1)
content.BackgroundTransparency = 1

local function close()
	screen.Enabled = false
end
closeButton.Activated:Connect(close)
dim.Activated:Connect(close)

local function open()
	content:ClearAllChildren()
	local people = peopleOf(myRaft())
	label(content, "MISSING PEOPLE", UDim2.fromScale(0.15, 0.03), UDim2.fromScale(0.7, 0.13), Color3.fromRGB(255, 245, 225), Enum.Font.FredokaOne, 2)
	local n = math.max(1, #people)
	for i, person in people do
		local w = 0.9 / n
		poster(content, person, UDim2.fromScale(0.05 + (i - 1) * w + w * 0.06, 0.19), UDim2.fromScale(w * 0.88, 0.76), TILTS[i] or 0, true)
		if person.found then
			seen[person.name] = true
		end
	end
	if #people == 0 then
		label(content, "Sail out to find them!", UDim2.fromScale(0.15, 0.45), UDim2.fromScale(0.7, 0.14), Color3.fromRGB(255, 245, 225), Enum.Font.FredokaOne, 2)
	end
	screen.Enabled = true
	boardFrame.Size = UDim2.fromScale(0.6, 0.5)
	TweenService:Create(boardFrame, TweenInfo.new(0.25, Enum.EasingStyle.Back), { Size = UDim2.fromScale(0.86, 0.72) }):Play()
	for board, gui in boards do -- the "!" goes away once you looked
		paintBoard(board, gui)
	end
end

ProximityPromptService.PromptTriggered:Connect(function(prompt)
	if prompt.Name == "MissingPrompt" then
		open()
	end
end)

-- Closes when a cutscene starts.
player:GetAttributeChangedSignal("InCutscene"):Connect(function()
	if player:GetAttribute("InCutscene") then
		close()
	end
end)
