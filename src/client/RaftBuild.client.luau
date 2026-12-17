--!strict
-- Raft building. No Build button (brother A 2026-12-09): you hold a piece stack from the tool bar (Toolbar.client,
-- HudBus "Tool" = "Piece:<PieceType>", Config.BUILD_PIECE_STACKS) and that is build mode. Client only shows a ghost
-- and sends requests; RaftService on the server checks and does everything.
--   Left click: place the held piece · X: remove · R: repair · the same number key again: put it away
-- Touch: tap the deck to pick a cell, then the mobile buttons (MobileHud.client.luau) Place / Remove /
-- Repair / Done, via HudBus actions BuildPlace / BuildRemove / BuildRepair. HudBus state "Building".
-- A piece costs its crafted item (Config.RAFT_PIECES[..].Cost, e.g. 1 Floor); the hint shows how many you hold.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local ActionAnims = require(script.Parent:WaitForChild("ActionAnims"))
local CanAct = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("CanAct"))
local requestEvent = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("RaftRequest") :: RemoteEvent

local player = Players.LocalPlayer
local HudBus = require(script.Parent:WaitForChild("HudBus"))
local camera = workspace.CurrentCamera
local rafts = workspace:WaitForChild("Rafts")

local building = false
local hoverX: number?, hoverZ: number? = nil, nil
local hoverLevel = 1 -- Config.RAFT_LEVELS: 1 = the water floor; the level you stand on is the level you build on
local LEVELS = Config.RAFT_LEVELS
local NEAR = { { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } }
local TALL: { [string]: boolean } = { Stairs = true, Lookout = true, UpperDeck = true, Flagpole = true }
local tapPoint: Vector2? = nil -- touch: where the player last tapped the world (screen px)

-- The piece in hand (from the tool bar's "Piece:<PieceType>"); nil = not building.
local heldPiece: string? = nil
local function pieceFromTool(tool: any): string?
	if typeof(tool) == "string" and tool:sub(1, 6) == "Piece:" then
		local pieceType = tool:sub(7)
		if (Config.RAFT_PIECES :: any)[pieceType] or Config.TORCH_KINDS[pieceType] or (Config.FLOOR_ADDONS :: any)[pieceType] then
			return pieceType
		end
	end
	return nil
end
-- What players call the piece (the stack's label), e.g. Foundation -> "Floor".
local function labelOf(pieceType: string): string
	for _, stack in Config.BUILD_PIECE_STACKS :: { { Piece: string, Label: string } } do
		if stack.Piece == pieceType then
			return stack.Label
		end
	end
	return pieceType
end

-- The stack's tool bar icon (Config.BUILD_PIECE_STACKS), for the ghost's tag.
local function iconOf(pieceType: string): string
	for _, stack in Config.BUILD_PIECE_STACKS :: { { Piece: string, Icon: string } } do
		if stack.Piece == pieceType then
			return stack.Icon
		end
	end
	return "🔥"
end

local ghost = Instance.new("Part")
ghost.Name = "RaftGhost"
ghost.Anchored = true
ghost.CanCollide = false
ghost.CanQuery = false
ghost.CanTouch = false
ghost.Transparency = 0.45
ghost.Material = Enum.Material.SmoothPlastic -- clean green transparent placement preview
local ghostGlow = Instance.new("SelectionBox")
ghostGlow.LineThickness = 0.1
ghostGlow.Transparency = 0.25
ghostGlow.Adornee = ghost
ghostGlow.Parent = ghost
local ghostTag = Instance.new("BillboardGui")
ghostTag.Size = UDim2.fromOffset(60, 60)
ghostTag.StudsOffset = Vector3.new(0, 3, 0)
ghostTag.AlwaysOnTop = true
ghostTag.Parent = ghost
local ghostIcon = Instance.new("TextLabel")
ghostIcon.Size = UDim2.fromScale(1, 1)
ghostIcon.BackgroundTransparency = 1
ghostIcon.TextScaled = true
ghostIcon.Text = "👆"
ghostIcon.Parent = ghostTag
ghost.Size = Vector3.new(Config.RAFT_CELL_SIZE, Config.RAFT_PIECE_THICKNESS, Config.RAFT_CELL_SIZE)

local gui = Instance.new("ScreenGui")
gui.Name = "RaftBuild"
gui.ResetOnSpawn = false
gui.Enabled = false
gui.Parent = player:WaitForChild("PlayerGui")

-- Sits above the bottom-centre hotbar spot (design.md §8), away from the middle-left survival bars.
local hint = Instance.new("TextLabel")
hint.AnchorPoint = Vector2.new(0.5, 1)
hint.Position = UDim2.new(0.5, 0, 1, -126) -- above the survival bars
hint.Size = UDim2.fromOffset(700, 28)
hint.BackgroundTransparency = 0.4
hint.BackgroundColor3 = Color3.fromRGB(25, 25, 31)
hint.TextColor3 = Color3.fromRGB(235, 245, 255)
hint.Font = Enum.Font.GothamBold
hint.TextScaled = true
hint.Parent = gui

-- "Floor ×6 · Click: place · ..." Display only: the server checks the cost.
local function hintText(): string
	local pieceType = heldPiece
	if not pieceType then
		return ""
	end
	local info = Config.RAFT_PIECES[pieceType] :: any
	local have = math.huge
	for item, n in (info and info.Cost) or {} do
		local v = player:GetAttribute("Item_" .. item)
		have = math.min(have, math.floor((if typeof(v) == "number" then v else 0) / n))
	end
	local count = if have == math.huge then "" else ` ×{have}`
	if HudBus.IsTouch() then
		return `{labelOf(pieceType)}{count}  ·  tap the deck`
	end
	if HudBus.IsGamepad() then
		local PadMap = require(script.Parent:WaitForChild("PadMap"))
		local k = Enum.KeyCode
		return `{labelOf(pieceType)}{count}  ·  {PadMap.Short(k.ButtonR2)}: place  ·  {PadMap.Short(k.ButtonL2)}: remove  ·  {PadMap.Short(k.ButtonY)}: fix  ·  {PadMap.Short(k.ButtonB)}: done`
	end
	return `{labelOf(pieceType)}{count}  ·  Click: place  ·  X: remove  ·  R: fix`
end
hint.Text = hintText()
player.AttributeChanged:Connect(function(attribute)
	if building and attribute:sub(1, 5) == "Item_" then
		hint.Text = hintText()
	end
end)

-- The crew's raft (its leader's), else our own. The server decides which raft a request acts on.
local function myRaft(): Model?
	local leaderId = player:GetAttribute("CrewLeaderId")
	local raft = (if typeof(leaderId) == "number" then rafts:FindFirstChild(`Raft_{leaderId}`) else nil)
		or rafts:FindFirstChild(`Raft_{player.UserId}`)
	if raft and raft:IsA("Model") then
		return raft
	end
	return nil
end

local function originOf(raft: Model): Vector3?
	local x, y, z = raft:GetAttribute("OriginX"), raft:GetAttribute("OriginY"), raft:GetAttribute("OriginZ")
	if typeof(x) == "number" and typeof(y) == "number" and typeof(z) == "number" then
		return Vector3.new(x, y, z)
	end
	return nil
end

-- A floor on a level (1 = water floor: "x,z" in the raft; upper floors: "x,z,L" in its Levels folder).
local function pieceAt(raft: Model, x: number, z: number, level: number): Instance?
	if level <= 1 then
		return raft:FindFirstChild(`{x},{z}`)
	end
	local f = raft:FindFirstChild("Levels")
	return f and f:FindFirstChild(`{x},{z},{level}`)
end
-- Same rule as the server (RaftService canHoldUpper), for the ghost's colour only.
local function heldFromBelow(raft: Model, x: number, z: number, level: number): boolean
	local below = pieceAt(raft, x, z, level - 1)
	return below ~= nil and not TALL[below:GetAttribute("Addon") :: any]
end
local function canHoldUpper(raft: Model, x: number, z: number, level: number): boolean
	local below = pieceAt(raft, x, z, level - 1)
	if below and TALL[below:GetAttribute("Addon") :: any] then
		return false
	end
	if heldFromBelow(raft, x, z, level) then
		return true
	end
	for _, d in NEAR do
		if pieceAt(raft, x + d[1], z + d[2], level) and heldFromBelow(raft, x + d[1], z + d[2], level) then
			return true
		end
	end
	return false
end

-- Cell under the mouse: where the mouse ray meets the deck's flat plane.
local function updateHover()
	hoverX, hoverZ = nil, nil
	local raft = myRaft()
	local origin = raft and originOf(raft)
	if not raft or not origin then
		ghost.Parent = nil
		return
	end
	-- Where you face, one floor ahead (brother A 2026-12-09: "can only see where to place by player direction and
	-- distance"): no mouse aiming, the same on PC and phones.
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not root or not root:IsA("BasePart") then
		ghost.Parent = nil
		return
	end
	-- Which level you stand on: feet height over the water deck, in steps of RAFT_LEVELS.Height.
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local feet = root.Position.Y - root.Size.Y / 2 - (if humanoid then humanoid.HipHeight else 2)
	local deckTop = origin.Y + Config.RAFT_PIECE_THICKNESS / 2
	local level = math.clamp(math.floor((feet - deckTop + 2) / LEVELS.Height) + 1, 1, LEVELS.Max)
	local up = (level - 1) * LEVELS.Height
	local look = root.CFrame.LookVector
	local flat = Vector3.new(look.X, 0, look.Z)
	flat = if flat.Magnitude > 1e-3 then flat.Unit else Vector3.new(0, 0, -1)
	local hit = root.Position + flat * Config.RAFT_CELL_SIZE * 0.85
	local isTorch = heldPiece ~= nil and (Config.TORCH_KINDS[heldPiece :: string] ~= nil or (Config.FLOOR_ADDONS :: any)[heldPiece :: string] ~= nil)
	if isTorch then
		-- A torch (wall, tower) goes on a floor: the one ahead if there is one, else the one you stand on.
		local ax = math.round((hit.X - origin.X) / Config.RAFT_CELL_SIZE)
		local az = math.round((hit.Z - origin.Z) / Config.RAFT_CELL_SIZE)
		if not pieceAt(raft, ax, az, level) then
			hit = root.Position
		end
	end
	local x = math.round((hit.X - origin.X) / Config.RAFT_CELL_SIZE)
	local z = math.round((hit.Z - origin.Z) / Config.RAFT_CELL_SIZE)
	if math.abs(x) > Config.RAFT_MAX_RADIUS or math.abs(z) > Config.RAFT_MAX_RADIUS then
		ghost.Parent = nil
		return
	end
	hoverX, hoverZ, hoverLevel = x, z, level
	local taken = pieceAt(raft, x, z, level) ~= nil
	local nextTo = false
	if level > 1 then
		nextTo = canHoldUpper(raft, x, z, level) -- up top: needs a floor under it (or one tile out from one)
	else
		for _, d in NEAR do
			nextTo = nextTo or raft:FindFirstChild(`{x + d[1]},{z + d[2]}`) ~= nil
		end
	end
	-- Green = you can put it here; yellow = a piece is here (X removes, R repairs); red = not next to the raft.
	local color = if taken then Color3.fromRGB(255, 200, 80) elseif nextTo then Color3.fromRGB(80, 235, 110) else Color3.fromRGB(240, 80, 70)
	local icon = if taken then "🔧" elseif nextTo then "👆" else "✖"
	local addonEdgeDir: { number }? = nil
	if isTorch then
		local piece = pieceAt(raft, x, z, level)
		local addonKind = (Config.FLOOR_ADDONS :: any)[heldPiece :: string] and heldPiece
		local free = piece ~= nil and (if addonKind then piece:GetAttribute("Addon") == nil else piece:GetAttribute("Torch") == nil)
		local addonInfo = if addonKind then (Config.FLOOR_ADDONS :: any)[addonKind] else nil
		if free and addonInfo and addonInfo.Edge then -- a wall / fence / gate needs one open side
			local bestDot, bestD = -math.huge, nil
			for _, d in NEAR do
				if pieceAt(raft, x + d[1], z + d[2], level) == nil then
					local dot = flat.X * d[1] + flat.Z * d[2]
					if dot > bestDot then
						bestDot = dot
						bestD = d
					end
				end
			end
			free = bestD ~= nil
			addonEdgeDir = bestD
		end
		if free and addonInfo and addonInfo.Stairs then -- stairs: room above, and not past the top level
			free = level < LEVELS.Max and pieceAt(raft, x, z, level + 1) == nil
		end
		if free and level > 1 and addonKind and not (addonInfo and (addonInfo.Edge or addonInfo.Stairs or addonInfo.Decor
			or addonInfo.Trophy or addonInfo.Height ~= nil or addonInfo.Upper or addonInfo.Flag or addonInfo.UpperAllowed)) then
			free = false -- powered raft systems stay on the water floor
		end
		color = if free then Color3.fromRGB(70, 235, 110) else Color3.fromRGB(240, 80, 70)
		icon = if not free then "✖" else iconOf(heldPiece :: string)
	end
	ghost.Color = color
	ghostGlow.Color3 = color
	ghostIcon.Text = icon
	local centerPos = origin + Vector3.new(x * Config.RAFT_CELL_SIZE, up, z * Config.RAFT_CELL_SIZE)
	local addonInfo = if heldPiece then (Config.FLOOR_ADDONS :: any)[heldPiece] else nil
	if addonEdgeDir and addonInfo and addonInfo.Edge then
		local h = addonInfo.Height or 6
		local half = Config.RAFT_CELL_SIZE / 2
		local dir = Vector3.new(addonEdgeDir[1], 0, addonEdgeDir[2])
		local topY = centerPos.Y + Config.RAFT_PIECE_THICKNESS / 2
		local edgeCF = CFrame.new(centerPos.X, topY, centerPos.Z) * CFrame.lookAt(Vector3.zero, dir) * CFrame.new(0, h / 2, -(half - 0.5))
		ghost.Size = Vector3.new(Config.RAFT_CELL_SIZE - 0.8, h, 0.7)
		ghost.CFrame = edgeCF
	else
		ghost.Size = Vector3.new(Config.RAFT_CELL_SIZE, Config.RAFT_PIECE_THICKNESS + 0.1, Config.RAFT_CELL_SIZE)
		ghost.CFrame = CFrame.new(centerPos)
	end
	ghost.Parent = workspace
end

-- Build mode = a piece stack in hand (Toolbar.client.luau sets HudBus "Tool").
local function setBuilding(pieceType: string?)
	heldPiece = pieceType
	local on = pieceType ~= nil
	hint.Text = hintText()
	if building == on then
		return
	end
	building = on
	gui.Enabled = on
	tapPoint = nil
	HudBus.SetState("Building", on)
	-- Touch: narrower, so it stays clear of the action arc bottom-right.
	hint.Size = UDim2.fromOffset(if HudBus.IsTouch() then 380 else 700, 28)
	hint.Text = hintText()
	if not on then
		ghost.Parent = nil
	end
end

local function send(action: string)
	if hoverX and hoverZ and CanAct.Check(player) then
		local isTorch = heldPiece ~= nil and Config.TORCH_KINDS[heldPiece :: string] ~= nil
		local isAddon = heldPiece ~= nil and (Config.FLOOR_ADDONS :: any)[heldPiece :: string] ~= nil
		if action == "Place" and isAddon then
			requestEvent:FireServer("Addon", hoverX, hoverZ, heldPiece, hoverLevel)
		elseif action == "Place" and isTorch then
			requestEvent:FireServer("Torch", hoverX, hoverZ, heldPiece, hoverLevel)
		else
			requestEvent:FireServer(action, hoverX, hoverZ, if action == "Place" then heldPiece else nil, hoverLevel)
		end
		ActionAnims.Play("Hammer", 1.6)
		if action == "Place" and heldPiece and (Config.RAFT_PIECES :: any)[heldPiece] then -- a floor set down: the boards thump first
			pcall(function()
				(require(script.Parent:WaitForChild("Audio")) :: any).Play("Board")
			end)
		end
	end
end

-- "Build" toggle (MobileHud's Done button): put the piece away, back to the hook.
HudBus.Register("Build", function()
	if building then
		HudBus.SetState("Tool", "Hook")
	end
end)
HudBus.StateChanged:Connect(function(key: string, value: any)
	if key == "Tool" then
		setBuilding(pieceFromTool(value))
	end
end)

UserInputService.InputBegan:Connect(function(input, processed)
	if processed then
		return
	end
	if building then
		if input.UserInputType == Enum.UserInputType.MouseButton1 then
			send("Place")
		elseif input.KeyCode == Enum.KeyCode.X then
			send("Remove")
		elseif input.KeyCode == Enum.KeyCode.R then
			send("Repair")
		end
	end
end)

-- Touch: a tap on the world (not on a button) picks the cell; the mobile buttons act on it.
UserInputService.TouchTapInWorld:Connect(function(position: Vector2, processedByUI: boolean)
	if building and not processedByUI then
		tapPoint = position
	end
end)

HudBus.RegisterAction("BuildPlace", function(down: boolean)
	if down and building then
		send("Place")
	end
end)
HudBus.RegisterAction("BuildRemove", function(down: boolean)
	if down and building then
		send("Remove")
	end
end)
HudBus.RegisterAction("BuildRepair", function(down: boolean)
	if down and building then
		send("Repair")
	end
end)

RunService.RenderStepped:Connect(function()
	if building then
		updateHover()
	end
end)

-- Short feedback when the server says no.
requestEvent.OnClientEvent:Connect(function(action: string, ok: boolean, reason: string?)
	if not ok and building then
		hint.Text = `{action}: {reason or "no"}`
		task.delay(1.5, function()
			hint.Text = hintText()
		end)
	end
end)
