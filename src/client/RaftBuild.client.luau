--!strict
-- Raft build mode (design.md §8: Build = B). Client only shows a ghost and sends requests;
-- RaftService on the server checks and does everything.
--   B: build mode on/off · Q: next piece · Left click: place · X: remove · R: repair
-- Pieces cost items (Config.RAFT_PIECES[..].Cost); the hint shows the cost and what you hold.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local requestEvent = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("RaftRequest") :: RemoteEvent

local player = Players.LocalPlayer
local HudBus = require(script.Parent:WaitForChild("HudBus"))
local camera = workspace.CurrentCamera
local rafts = workspace:WaitForChild("Rafts")

local building = false
local hoverX: number?, hoverZ: number? = nil, nil

-- Pieces you can pick with Q, in this order.
local PIECE_ORDER = { "Foundation", "Workbench", "Workshop", "Reinforced" }
local pieceIndex = 1

local ghost = Instance.new("Part")
ghost.Name = "RaftGhost"
ghost.Anchored = true
ghost.CanCollide = false
ghost.CanQuery = false
ghost.CanTouch = false
ghost.Transparency = 0.6
ghost.Material = Enum.Material.ForceField
ghost.Size = Vector3.new(Config.RAFT_CELL_SIZE, Config.RAFT_PIECE_THICKNESS, Config.RAFT_CELL_SIZE)

local gui = Instance.new("ScreenGui")
gui.Name = "RaftBuild"
gui.ResetOnSpawn = false
gui.Enabled = false
gui.Parent = player:WaitForChild("PlayerGui")

-- Sits above the bottom-centre hotbar spot (design.md §8), away from the middle-left survival bars.
local hint = Instance.new("TextLabel")
hint.AnchorPoint = Vector2.new(0.5, 1)
hint.Position = UDim2.new(0.5, 0, 1, -90)
hint.Size = UDim2.fromOffset(700, 28)
hint.BackgroundTransparency = 0.4
hint.BackgroundColor3 = Color3.fromRGB(10, 25, 40)
hint.TextColor3 = Color3.fromRGB(235, 245, 255)
hint.Font = Enum.Font.GothamBold
hint.TextScaled = true
hint.Parent = gui

-- "BUILD Foundation (Plank 3/2) · Q: next · ..." Display only: the server checks the cost.
local function hintText(): string
	local pieceType = PIECE_ORDER[pieceIndex]
	local info = Config.RAFT_PIECES[pieceType] :: any
	local parts = {}
	for item, n in (info and info.Cost) or {} do
		local v = player:GetAttribute("Item_" .. item)
		table.insert(parts, `{item} {if typeof(v) == "number" then v else 0}/{n}`)
	end
	table.sort(parts)
	local cost = if #parts > 0 then ` ({table.concat(parts, ", ")})` else ""
	return `BUILD {pieceType}{cost}  ·  Q: next  ·  Click: place  ·  X: remove  ·  R: repair  ·  B: exit`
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

-- Cell under the mouse: where the mouse ray meets the deck's flat plane.
local function updateHover()
	hoverX, hoverZ = nil, nil
	local raft = myRaft()
	local origin = raft and originOf(raft)
	if not raft or not origin then
		ghost.Parent = nil
		return
	end
	local mouse = UserInputService:GetMouseLocation()
	local ray = camera:ViewportPointToRay(mouse.X, mouse.Y)
	if math.abs(ray.Direction.Y) < 1e-4 then
		ghost.Parent = nil
		return
	end
	local t = (origin.Y - ray.Origin.Y) / ray.Direction.Y
	if t <= 0 then
		ghost.Parent = nil
		return
	end
	local hit = ray.Origin + ray.Direction * t
	local x = math.round((hit.X - origin.X) / Config.RAFT_CELL_SIZE)
	local z = math.round((hit.Z - origin.Z) / Config.RAFT_CELL_SIZE)
	if math.abs(x) > Config.RAFT_MAX_RADIUS or math.abs(z) > Config.RAFT_MAX_RADIUS then
		ghost.Parent = nil
		return
	end
	hoverX, hoverZ = x, z
	local taken = raft:FindFirstChild(`{x},{z}`) ~= nil
	ghost.Color = if taken then Color3.fromRGB(255, 200, 80) else Color3.fromRGB(120, 220, 255)
	ghost.Size = Vector3.new(Config.RAFT_CELL_SIZE, Config.RAFT_PIECE_THICKNESS + 0.1, Config.RAFT_CELL_SIZE)
	ghost.Position = origin + Vector3.new(x * Config.RAFT_CELL_SIZE, 0, z * Config.RAFT_CELL_SIZE)
	ghost.Parent = workspace
end

local function setBuilding(on: boolean)
	building = on
	gui.Enabled = on
	hint.Text = hintText()
	if not on then
		ghost.Parent = nil
	end
end

local function send(action: string)
	if hoverX and hoverZ then
		requestEvent:FireServer(action, hoverX, hoverZ, if action == "Place" then PIECE_ORDER[pieceIndex] else nil)
	end
end

HudBus.Register("Build", function()
	setBuilding(not building)
end)

UserInputService.InputBegan:Connect(function(input, processed)
	if processed then
		return
	end
	if input.KeyCode == Enum.KeyCode.B then
		setBuilding(not building)
	elseif building then
		if input.UserInputType == Enum.UserInputType.MouseButton1 then
			send("Place")
		elseif input.KeyCode == Enum.KeyCode.Q then
			pieceIndex = pieceIndex % #PIECE_ORDER + 1
			hint.Text = hintText()
		elseif input.KeyCode == Enum.KeyCode.X then
			send("Remove")
		elseif input.KeyCode == Enum.KeyCode.R then
			send("Repair")
		end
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
