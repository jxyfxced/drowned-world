--!strict
-- The whale's look (row 73 extra 4). Looks only, on each client: for every pass WhaleService puts in workspace.Whales
-- (a Configuration with FromX/FromZ/ToX/ToZ, SurfaceY, StartAt, Seconds), this builds a whale from parts and swims it
-- along the path on server time: deep at the ends, up near the surface under the raft, a tail beat, and a spout of
-- spray at SpoutAt. A small toast says "A whale!" and, when its gift lands near you, where it is.
-- Never fires a remote; the gift crate and its prompt are the server's. Tunables: Config.WHALE.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local Audio = require(script.Parent:WaitForChild("Audio"))
local WaterFx = require(script.Parent:WaitForChild("WaterFx"))

local W = Config.WHALE
local player = Players.LocalPlayer
local folder = workspace:WaitForChild("Whales")

-- Toast ----------------------------------------------------------------------

local gui = Instance.new("ScreenGui")
gui.Name = "WhaleToast"
gui.ResetOnSpawn = false
gui.DisplayOrder = 6
gui.Parent = player:WaitForChild("PlayerGui")

local toast = Instance.new("TextLabel")
toast.Name = "Toast"
toast.AnchorPoint = Vector2.new(0.5, 0)
toast.Position = UDim2.new(0.5, 0, 0.16, 0)
toast.Size = UDim2.fromOffset(380, 34)
toast.BackgroundColor3 = Color3.fromRGB(16, 34, 52)
toast.BackgroundTransparency = 0.25
toast.Font = Enum.Font.GothamBold
toast.TextSize = 18
toast.TextColor3 = Color3.new(1, 1, 1)
toast.Visible = false
toast.Parent = gui
local corner = Instance.new("UICorner")
corner.CornerRadius = UDim.new(0, 8)
corner.Parent = toast

local toastToken = 0
local function showToast(text: string, seconds: number)
	toastToken += 1
	local token = toastToken
	toast.Text = text
	toast.Visible = true
	task.delay(seconds, function()
		if token == toastToken then
			toast.Visible = false
		end
	end)
end

local function myPosition(): Vector3?
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	return root and root.Position
end

-- The model -----------------------------------------------------------------------

-- An ellipsoid part (a sphere mesh scaled by the part's size).
local function blob(model: Model, name: string, size: Vector3, color: Color3): BasePart
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.Color = color
	p.Material = Enum.Material.SmoothPlastic
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	local mesh = Instance.new("SpecialMesh")
	mesh.MeshType = Enum.MeshType.Sphere
	mesh.Parent = p
	p.Parent = model
	return p
end

type Piece = { part: BasePart, offset: CFrame, tail: boolean }

-- Body axis: forward is -Z. L = length.
local function build(): (Model, { Piece })
	local L = W.Length
	local model = Instance.new("Model")
	model.Name = "WhaleLook"
	local pieces: { Piece } = {}
	local function add(name: string, size: Vector3, offset: CFrame, color: Color3, tail: boolean?)
		table.insert(pieces, { part = blob(model, name, size, color), offset = offset, tail = tail == true })
	end
	add("Body", Vector3.new(L * 0.26, L * 0.22, L * 0.62), CFrame.new(0, 0, -L * 0.08), W.Color)
	add("Head", Vector3.new(L * 0.24, L * 0.2, L * 0.34), CFrame.new(0, L * 0.005, -L * 0.33), W.Color)
	add("Belly", Vector3.new(L * 0.2, L * 0.12, L * 0.56), CFrame.new(0, -L * 0.06, -L * 0.14), W.BellyColor)
	add("Stock", Vector3.new(L * 0.12, L * 0.1, L * 0.38), CFrame.new(0, L * 0.01, L * 0.3), W.Color, true)
	add("FlukeL", Vector3.new(L * 0.2, L * 0.02, L * 0.1), CFrame.new(-L * 0.09, L * 0.01, L * 0.5) * CFrame.Angles(0, math.rad(-25), 0), W.Color, true)
	add("FlukeR", Vector3.new(L * 0.2, L * 0.02, L * 0.1), CFrame.new(L * 0.09, L * 0.01, L * 0.5) * CFrame.Angles(0, math.rad(25), 0), W.Color, true)
	add("FinL", Vector3.new(L * 0.16, L * 0.015, L * 0.07), CFrame.new(-L * 0.15, -L * 0.06, -L * 0.2) * CFrame.Angles(0, math.rad(30), math.rad(-20)), W.Color)
	add("FinR", Vector3.new(L * 0.16, L * 0.015, L * 0.07), CFrame.new(L * 0.15, -L * 0.06, -L * 0.2) * CFrame.Angles(0, math.rad(-30), math.rad(20)), W.Color)
	add("EyeL", Vector3.new(L * 0.015, L * 0.015, L * 0.015), CFrame.new(-L * 0.115, -L * 0.02, -L * 0.4), Color3.new(0.05, 0.05, 0.05))
	add("EyeR", Vector3.new(L * 0.015, L * 0.015, L * 0.015), CFrame.new(L * 0.115, -L * 0.02, -L * 0.4), Color3.new(0.05, 0.05, 0.05))
	model.Parent = workspace
	return model, pieces
end

local function makeSpout(at: Vector3): BasePart
	local p = Instance.new("Part")
	p.Name = "WhaleSpout"
	p.Size = Vector3.new(1, 1, 1)
	p.Transparency = 1
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.Position = at
	local e = Instance.new("ParticleEmitter")
	e.Texture = Config.WATER_FX.Pictures.Droplet -- a column of crisp water drops, no soft mist
	e.Orientation = Enum.ParticleOrientation.VelocityParallel
	e.Color = ColorSequence.new(Color3.fromRGB(255, 255, 255), Color3.fromRGB(205, 242, 255))
	e.LightEmission = 0.1
	e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.7), NumberSequenceKeypoint.new(1, 0.25) })
	e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.85, 0), NumberSequenceKeypoint.new(1, 1) })
	e.Lifetime = NumberRange.new(1.2, 1.8)
	e.Speed = NumberRange.new(22, 30)
	e.SpreadAngle = Vector2.new(9, 9)
	e.Acceleration = Vector3.new(0, -22, 0)
	e.EmissionDirection = Enum.NormalId.Top
	e.Rate = 90
	e.Parent = p
	p.Parent = workspace
	return p
end

-- One pass --------------------------------------------------------------------------

local function swim(pass: Instance)
	local from = Vector3.new(pass:GetAttribute("FromX") :: number, 0, pass:GetAttribute("FromZ") :: number)
	local to = Vector3.new(pass:GetAttribute("ToX") :: number, 0, pass:GetAttribute("ToZ") :: number)
	local surfaceY = pass:GetAttribute("SurfaceY") :: number
	local startAt = pass:GetAttribute("StartAt") :: number
	local seconds = pass:GetAttribute("Seconds") :: number
	if not (from and to and surfaceY and startAt and seconds) then
		return
	end
	local dir = (to - from).Unit
	local mid = (from + to) / 2
	local me = myPosition()
	if me and (Vector3.new(me.X, 0, me.Z) - mid).Magnitude <= W.BannerRange then
		showToast("A whale! It's swimming under the raft.", 5)
	end

	local model, pieces = build()
	local spouted = false
	local conn: RBXScriptConnection
	conn = RunService.RenderStepped:Connect(function()
		local t = (workspace:GetServerTimeNow() - startAt) / seconds
		if t >= 1 or not pass.Parent then
			conn:Disconnect()
			model:Destroy()
			return
		end
		t = math.max(t, 0)
		local rise = math.sin(math.pi * t) -- 0 at the ends, 1 under the raft
		local depth = W.DeepY - (W.DeepY - W.ShallowY) * rise
		local slope = -(W.DeepY - W.ShallowY) * math.pi * math.cos(math.pi * t) / (2 * W.HalfLength) -- dy/dx
		local pos = from:Lerp(to, t) + Vector3.new(0, surfaceY - depth, 0)
		local now = os.clock()
		local base = CFrame.lookAt(pos, pos + dir) * CFrame.Angles(math.atan(-slope) + math.sin(now * 1.4) * 0.03, 0, 0)
		local beat = math.sin(now * 1.8) * 0.28
		for _, piece in pieces do
			local cf = base * piece.offset
			if piece.tail then
				-- tail beat: swing up/down around the tail's root behind the body
				local root = CFrame.new(0, 0, W.Length * 0.12)
				cf = base * root * CFrame.Angles(beat, 0, 0) * root:Inverse() * piece.offset
			end
			piece.part.CFrame = cf
		end
		if not spouted and t >= W.SpoutAt then
			spouted = true
			local head = base * CFrame.new(0, 0, -W.Length * 0.3)
			local spout = makeSpout(Vector3.new(head.X, surfaceY + 0.5, head.Z))
			Audio.Play("Splash", spout.Position, 0.55)
			WaterFx.Splash(spout.Position, 0.9) -- close to a whale's spout: wet screen
			task.delay(W.SpoutSeconds, function()
				local e = spout:FindFirstChildOfClass("ParticleEmitter")
				if e then
					e.Enabled = false
				end
				task.delay(2, function()
					spout:Destroy()
				end)
			end)
		end
	end)
end

folder.ChildAdded:Connect(function(child)
	if child:IsA("Configuration") then
		task.defer(swim, child) -- attributes are set before parenting; defer is just to be safe
	elseif child:IsA("BasePart") and child.Name == "WhaleGift" then
		local me = myPosition()
		if me and (me - child.Position).Magnitude <= W.BannerRange then
			showToast("The whale left a gift on your deck!", 5)
		end
	end
end)
for _, child in folder:GetChildren() do
	if child:IsA("Configuration") then
		task.spawn(swim, child)
	end
end
