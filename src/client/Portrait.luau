--!strict
-- A person's real look in a picture (brother A phone test 2026-12-12: "I want the characters on the map to actually
-- look like the people that you find"). A ViewportFrame with a copy of the same dressed model the game uses for them
-- (ReplicatedStorage.CutsceneActors, built by ActorService from NpcLooks: the helper on your raft, the movie, the
-- camp), framed on the head and shoulders. Not found yet: the same shape as a dark silhouette with a "?".
--   Portrait.Make(parent, name, opts?) -> ViewportFrame
--     opts.silhouette  = true: a dark shape (people you have not found)
--     opts.zIndex      = ZIndex of the picture
--     opts.full        = true: head to waist instead of head and shoulders
-- Display only. The picture fills its parent (Size 1,1); put it in a sized, clipped frame.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Portrait = {}

type Opts = { silhouette: boolean?, zIndex: number?, full: boolean? }

local function fill(vp: ViewportFrame, source: Model, opts: Opts)
	local world = Instance.new("WorldModel") -- (humanoid clothes and hair render inside a WorldModel)
	world.Parent = vp
	local model = source:Clone()
	for _, d in model:GetDescendants() do
		if d:IsA("LuaSourceContainer") or d:IsA("ProximityPrompt") or d:IsA("BillboardGui") then
			d:Destroy()
		elseif d:IsA("BasePart") then
			d.Anchored = true
		elseif d:IsA("Humanoid") then
			d.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
		end
	end
	model:PivotTo(CFrame.new())
	model.Parent = world
	local head = model:FindFirstChild("Head") :: BasePart?
	local root = (model:FindFirstChild("HumanoidRootPart") or model.PrimaryPart or head) :: BasePart?
	if not head or not root then
		return
	end
	local front = root.CFrame.LookVector
	local right = root.CFrame.RightVector
	local h = head.Size.Y
	local focus = head.Position + Vector3.new(0, if opts.full then -h * 1.6 else -h * 0.35, 0)
	local dist = if opts.full then h * 9 else h * 5.2
	-- a little from the side (three-quarter view) and a touch from above: friendlier than straight on
	local eye = focus + (front * 0.94 + right * 0.34).Unit * dist + Vector3.new(0, h * 0.25, 0)
	local cam = Instance.new("Camera")
	cam.FieldOfView = 30
	cam.CFrame = CFrame.lookAt(eye, focus)
	cam.Parent = vp
	vp.CurrentCamera = cam
end

function Portrait.Make(parent: Instance, name: string, opts: Opts?): ViewportFrame
	local o: Opts = opts or {}
	local vp = Instance.new("ViewportFrame")
	vp.Name = "Portrait"
	vp.Size = UDim2.fromScale(1, 1)
	vp.BackgroundTransparency = 1
	vp.Ambient = Color3.fromRGB(175, 175, 185)
	vp.LightColor = Color3.fromRGB(255, 248, 235)
	vp.LightDirection = Vector3.new(-0.6, -1, -0.8)
	vp.ZIndex = o.zIndex or 2
	if o.silhouette then
		vp.ImageColor3 = Color3.fromRGB(28, 26, 40)
		local q = Instance.new("TextLabel")
		q.Name = "Unknown"
		q.BackgroundTransparency = 1
		q.AnchorPoint = Vector2.new(0.5, 0.5)
		q.Position = UDim2.fromScale(0.5, 0.42)
		q.Size = UDim2.fromScale(0.5, 0.5)
		q.Font = Enum.Font.FredokaOne
		q.TextScaled = true
		q.Text = "?"
		q.TextColor3 = Color3.fromRGB(255, 255, 255)
		q.TextStrokeTransparency = 0.4
		q.ZIndex = (o.zIndex or 2) + 1
		q.Parent = vp
	end
	vp.Parent = parent
	task.spawn(function()
		local folder = ReplicatedStorage:WaitForChild("CutsceneActors", 30)
		local source = folder and (folder:FindFirstChild(name) or folder:WaitForChild(name, 30))
		if source and source:IsA("Model") and vp.Parent then
			fill(vp, source, o)
		end
	end)
	return vp
end

return Portrait
