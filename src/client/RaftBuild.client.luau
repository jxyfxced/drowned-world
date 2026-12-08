--!strict
-- Raft build mode (design.md §8: Build = B). Client only shows a ghost and sends requests;
-- RaftService on the server checks and does everything.
--   B: build mode on/off · Left click: place Foundation · X: remove · R: repair

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local requestEvent = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("RaftRequest") :: RemoteEvent

local player = Players.LocalPlayer
local camera = workspace.CurrentCamera
local rafts = workspace:WaitForChild("Rafts")

local building = false
local hoverX: number?, hoverZ: number? = nil, nil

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
hint.Size = UDim2.fromOffset(460, 28)
hint.BackgroundTransparency = 0.4
hint.BackgroundColor3 = Color3.fromRGB(10, 25, 40)
hint.TextColor3 = Color3.fromRGB(235, 245, 255)
hint.Font = Enum.Font.GothamBold
hint.TextScaled = true
hint.Text = "BUILD  ·  Click: place  ·  X: remove  ·  R: repair  ·  B: exit"
hint.Parent = gui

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
	if not on then
		ghost.Parent = nil
	end
end

local function send(action: string)
	if hoverX and hoverZ then
		requestEvent:FireServer(action, hoverX, hoverZ, if action == "Place" then "Foundation" else nil)
	end
end

UserInputService.InputBegan:Connect(function(input, processed)
	if processed then
		return
	end
	if input.KeyCode == Enum.KeyCode.B then
		setBuilding(not building)
	elseif building then
		if input.UserInputType == Enum.UserInputType.MouseButton1 then
			send("Place")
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
			hint.Text = "BUILD  ·  Click: place  ·  X: remove  ·  R: repair  ·  B: exit"
		end)
	end
end)
