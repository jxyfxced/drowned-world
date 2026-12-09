--!strict
-- Simple building (brother A 2026-12-09: "building should be simple, only there or isn't there, shouldn't need an
-- entire tab for it"). While you are on your raft, every empty spot next to it shows a "+" button with its price
-- (2 planks). Tap / click it and a floor is there. No crafting, no tool slot, no build mode.
-- The server (RaftService "Place") checks the spot and takes the planks; this script only shows and asks.
-- Torches the same way: carry a Torch or Lantern and a 🔥 button shows on every edge floor without one; tap it and
-- the light is there (RaftService "Torch"; LightService grows the safe circle).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local ActionAnims = require(script.Parent:WaitForChild("ActionAnims"))
local HudBus = require(script.Parent:WaitForChild("HudBus"))
local requestEvent = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("RaftRequest") :: RemoteEvent

local player = Players.LocalPlayer
local rafts = workspace:WaitForChild("Rafts")

local PIECE = "Foundation"
local COST = (Config.RAFT_PIECES :: any)[PIECE].Cost :: { [string]: number }
local PLANKS = COST.Plank or 0
local SHOW_RANGE = 40 -- studs past the raft's edge where the + spots show
local MAX_SPOTS = 24

local folder = Instance.new("Folder")
folder.Name = "FloorSpots"
folder.Parent = workspace
-- Buttons live on one ScreenGui and follow their spot every frame (like PlaceMarkers): works with mouse and touch.
local guiFolder = Instance.new("ScreenGui")
guiFolder.Name = "FloorSpotButtons"
guiFolder.ResetOnSpawn = false
guiFolder.IgnoreGuiInset = true
guiFolder.DisplayOrder = -1 -- under the HUD
guiFolder.Parent = player:WaitForChild("PlayerGui")
local MAX_SHOW = 90 -- studs from the camera

local spots: { [string]: { part: Part, gui: Frame, button: TextButton } } = {}
local torchSpots: { [string]: Frame } = {}
local follow: { [Frame]: () -> Vector3 } = {} -- button frame -> its world point

local function holder(name: string, size: number, at: () -> Vector3): Frame
	local f = Instance.new("Frame")
	f.Name = name
	f.AnchorPoint = Vector2.new(0.5, 0.5)
	f.BackgroundTransparency = 1
	f.Size = UDim2.fromOffset(size, size)
	f.Visible = false
	f.Parent = guiFolder
	follow[f] = at
	f.Destroying:Connect(function()
		follow[f] = nil
	end)
	return f
end

RunService.RenderStepped:Connect(function()
	local cam = workspace.CurrentCamera
	if not cam then
		return
	end
	for f, at in follow do
		local world = at()
		local v, onScreen = cam:WorldToViewportPoint(world)
		local near = (world - cam.CFrame.Position).Magnitude <= MAX_SHOW
		f.Visible = onScreen and near
		if f.Visible then
			f.Position = UDim2.fromOffset(v.X, v.Y)
		end
	end
end)

-- The best light you carry (Lantern before Torch), or nil.
local function bestTorch(): string?
	local best, order = nil, -1
	for kind, info in Config.TORCH_KINDS do
		local v = player:GetAttribute("Item_" .. kind)
		if typeof(v) == "number" and v >= 1 and info.Order > order then
			best, order = kind, info.Order
		end
	end
	return best
end

local function makeTorchSpot(key: string, x: number, z: number, piece: BasePart, kind: string)
	local gui = holder("Torch" .. key, 54, function()
		return piece.Position + Vector3.new(0, 2.5, 0)
	end)
	local button = Instance.new("TextButton")
	button.Size = UDim2.fromScale(1, 1)
	button.BackgroundColor3 = Color3.fromRGB(255, 150, 50)
	button.TextColor3 = Color3.new(1, 1, 1)
	button.Font = Enum.Font.FredokaOne
	button.TextScaled = true
	button.Text = "🔥"
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(1, 0)
	corner.Parent = button
	local stroke = Instance.new("UIStroke")
	stroke.Thickness = 3
	stroke.Color = Color3.new(1, 1, 1)
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Parent = button
	button.Parent = gui
	button.Activated:Connect(function()
		local k = bestTorch()
		if k then
			requestEvent:FireServer("Torch", x, z, k)
			ActionAnims.Play("Hammer", 1.6)
		end
	end)
	gui:SetAttribute("Kind", kind)
	torchSpots[key] = gui
end

local function myRaft(): Model?
	local leaderId = player:GetAttribute("CrewLeaderId")
	local raft = (if typeof(leaderId) == "number" then rafts:FindFirstChild(`Raft_{leaderId}`) else nil)
		or rafts:FindFirstChild(`Raft_{player.UserId}`)
	return if raft and raft:IsA("Model") then raft else nil
end

local function planks(): number
	local v = player:GetAttribute("Item_Plank")
	return if typeof(v) == "number" then v else 0
end

local function clear(key: string)
	local s = spots[key]
	if s then
		s.part:Destroy()
		s.gui:Destroy()
		spots[key] = nil
	end
end

local function makeSpot(key: string, x: number, z: number, at: Vector3)
	local part = Instance.new("Part")
	part.Name = key
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Material = Enum.Material.WoodPlanks
	part.Color = Color3.fromRGB(255, 236, 170)
	part.Transparency = 0.7
	part.Size = Vector3.new(Config.RAFT_CELL_SIZE - 1, 0.2, Config.RAFT_CELL_SIZE - 1)
	part.Position = at + Vector3.new(0, Config.RAFT_PIECE_THICKNESS / 2, 0)
	part.Parent = folder

	local spotAt = part.Position + Vector3.new(0, 1.5, 0)
	local gui = holder(key, 64, function()
		return spotAt
	end)
	local button = Instance.new("TextButton")
	button.Size = UDim2.fromScale(1, 1)
	button.BackgroundColor3 = Color3.fromRGB(70, 200, 110)
	button.BackgroundTransparency = 0.1
	button.TextColor3 = Color3.new(1, 1, 1)
	button.Font = Enum.Font.FredokaOne
	button.TextScaled = true
	button.Text = `+\n{PLANKS}🪓` -- 🪓 = Plank in ItemInfo (🪵 shows as an empty box in Roblox fonts)
	button.AutoButtonColor = true
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(1, 0)
	corner.Parent = button
	local stroke = Instance.new("UIStroke")
	stroke.Thickness = 3
	stroke.Color = Color3.new(1, 1, 1)
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Parent = button
	local pad = Instance.new("UIPadding")
	pad.PaddingTop = UDim.new(0.12, 0)
	pad.PaddingBottom = UDim.new(0.12, 0)
	pad.Parent = button
	button.Parent = gui
	button.Activated:Connect(function()
		requestEvent:FireServer("Place", x, z, PIECE)
		ActionAnims.Play("Hammer", 1.6)
	end)
	spots[key] = { part = part, gui = gui, button = button }
end

local function refresh()
	local raft = myRaft()
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local ox, oy, oz = nil, nil, nil
	if raft then
		ox, oy, oz = raft:GetAttribute("OriginX"), raft:GetAttribute("OriginY"), raft:GetAttribute("OriginZ")
	end
	local show = raft ~= nil
		and root ~= nil
		and typeof(ox) == "number"
		and typeof(oy) == "number"
		and typeof(oz) == "number"
		and player:GetAttribute("InLobby") ~= true
		and player:GetAttribute("InCutscene") == nil
		and not HudBus.GetState("Building")
	local want: { [string]: { x: number, z: number, at: Vector3 } } = {}
	if show and raft and root and root:IsA("BasePart") then
		local origin = Vector3.new(ox :: number, oy :: number, oz :: number)
		-- The raft's size: furthest piece from the core.
		local far = 0
		local cells: { [string]: boolean } = {}
		for _, piece in raft:GetChildren() do
			local gx, gz = piece:GetAttribute("GridX"), piece:GetAttribute("GridZ")
			if typeof(gx) == "number" and typeof(gz) == "number" then
				cells[`{gx},{gz}`] = true
				far = math.max(far, math.abs(gx), math.abs(gz))
			end
		end
		local flatDist = (Vector3.new(root.Position.X, 0, root.Position.Z) - Vector3.new(origin.X, 0, origin.Z)).Magnitude
		if flatDist <= (far + 1) * Config.RAFT_CELL_SIZE + SHOW_RANGE then
			local count = 0
			for key in cells do
				local gx, gz = string.match(key, "^(-?%d+),(-?%d+)$")
				local cx, cz = tonumber(gx) :: number, tonumber(gz) :: number
				for _, d in { { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } } do
					local x, z = cx + d[1], cz + d[2]
					local k = `{x},{z}`
					if not cells[k] and not want[k] and math.abs(x) <= Config.RAFT_MAX_RADIUS and math.abs(z) <= Config.RAFT_MAX_RADIUS and count < MAX_SPOTS then
						want[k] = { x = x, z = z, at = origin + Vector3.new(x * Config.RAFT_CELL_SIZE, 0, z * Config.RAFT_CELL_SIZE) }
						count += 1
					end
				end
			end
		end
	end
	for key in spots do
		if not want[key] then
			clear(key)
		end
	end
	-- 🔥 on edge floors without a light, while you carry one.
	local wantTorch: { [string]: { x: number, z: number, piece: BasePart } } = {}
	local kind = bestTorch()
	if show and raft and kind and next(want) ~= nil then
		for key, w in want do
			for _, d in { { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } } do
				local px, pz = w.x + d[1], w.z + d[2]
				local piece = raft:FindFirstChild(`{px},{pz}`)
				local k = `{px},{pz}`
				if piece and piece:IsA("BasePart") and piece:GetAttribute("Torch") == nil and piece:GetAttribute("PieceType") ~= "Core" then
					wantTorch[k] = { x = px, z = pz, piece = piece }
				end
			end
		end
	end
	for key, gui in torchSpots do
		if not wantTorch[key] then
			gui:Destroy()
			torchSpots[key] = nil
		end
	end
	for key, w in wantTorch do
		if not torchSpots[key] then
			makeTorchSpot(key, w.x, w.z, w.piece, kind :: string)
		end
	end
	local canPay = planks() >= PLANKS
	for key, w in want do
		if not spots[key] then
			makeSpot(key, w.x, w.z, w.at)
		end
		local s = spots[key]
		s.button.BackgroundColor3 = if canPay then Color3.fromRGB(70, 200, 110) else Color3.fromRGB(130, 130, 140)
	end
end

task.spawn(function()
	while true do
		refresh()
		task.wait(0.4)
	end
end)
