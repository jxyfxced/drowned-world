--!strict
-- Place lookouts (B-AI, tasks "Explore round 2"; A-AI's idea: "give your place models the same thing: one climb + view
-- + one dated note each"). Beside every ACT1_PLACES place, on the side facing the town middle, survivors built a
-- little wooden lookout: four legs in the water, a ladder (TrussPart) on the town side, a railed platform with a view
-- over the place and a flag, and one dated note on a board (story.md "Place lookouts"). Built here from plain parts
-- per crew town, so the shared map stays untouched. Config.LOOKOUT.
-- Reading a note: Remotes.Explore ("Note", title, text) to that player (A-AI's ExploreNote popup); the reader's own
-- raft gets attribute "Note_<Place>" = true (for objectives / the log later).
-- Public: none.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local Places = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Places"))
local RaftService = require(script.Parent:WaitForChild("RaftService"))

local LookoutService = {}

local folder: Folder
local built: { [Model]: Model } = {}
local radiusCache: { [string]: number } = {}

-- Light, sun-bleached wood (A-AI 2026-12-10 landscape pass): the old dark brown read as black oil-rig towers.
local WOOD = Color3.fromRGB(205, 160, 106)
local DARK = Color3.fromRGB(168, 122, 78)
local FLAGS = { Color3.fromRGB(230, 80, 60), Color3.fromRGB(250, 200, 60), Color3.fromRGB(70, 160, 220), Color3.fromRGB(240, 240, 235) }

local function part(parent: Instance, name: string, size: Vector3, cf: CFrame, color: Color3, material: Enum.Material?): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = material or Enum.Material.WoodPlanks
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = parent
	return p
end

local function radiusOf(entry: Places.Entry): number
	local r = radiusCache[entry.Name]
	if r == nil then
		local ok, got = pcall(Places.Radius, entry)
		r = if ok and typeof(got) == "number" then got else 0
		radiusCache[entry.Name] = r
	end
	return r :: number
end

-- Where a place's lookout stands: between the place and the town middle, just outside the place, facing the town.
local function lookoutCf(town: Vector3, entry: Places.Entry): CFrame
	local L = Config.LOOKOUT
	local centre = town + Places.Offset(entry.Bearing, entry.Distance)
	local r = radiusOf(entry)
	local gap = if r > 0 then r + L.Gap else L.MaxGap
	gap = math.min(gap, entry.Distance * 0.6) -- never closer to the town middle than 40% of the way
	local at = centre - Places.Offset(entry.Bearing, gap)
	return CFrame.lookAt(at, Vector3.new(town.X, 0, town.Z)) -- -Z (LookVector) = the town side
end

local function build(raft: Model, remote: RemoteEvent)
	if built[raft] or not raft.Parent then
		return
	end
	local town = Places.TownOf(raft)
	if not town then
		return
	end
	local L = Config.LOOKOUT
	local m = Instance.new("Model")
	m.Name = "Lookouts"
	m:SetAttribute("RaftName", raft.Name)
	for i, entry in Places.List() do
		local info = L.Notes[entry.Name]
		if info then
			local sub = Instance.new("Model")
			sub.Name = entry.Name
			-- lower than its own place (brother A 2026-12-10 "organize the landscape ... like popular games"): the
			-- place's building is the landmark; the tower is a small perch beside it, never the tallest thing there
			local okTop, top = pcall(Places.Top, entry)
			local h = if okTop and typeof(top) == "number" and top > 0
				then math.clamp(math.floor(top * L.PlaceShare), L.MinHeight, L.Height)
				else L.Height
			local base = lookoutCf(town, entry) + Vector3.new(0, Config.LANDMARK_BASE_Y, 0)
			-- legs from under the sea up past the platform (rail posts), two cross braces
			for _, s in { Vector2.new(-1, -1), Vector2.new(1, -1), Vector2.new(-1, 1), Vector2.new(1, 1) } do
				part(sub, "Leg", Vector3.new(1.2, h + 14, 1.2), base * CFrame.new(s.X * 3.6, (h - 10) / 2 + 3, s.Y * 3.6), DARK)
			end
			for _, z in { -3.6, 3.6 } do
				part(sub, "Brace", Vector3.new(9.4, 0.5, 0.5), base * CFrame.new(0, h * 0.45, z) * CFrame.Angles(0, 0, math.rad(if z < 0 then 40 else -40)), DARK)
			end
			-- the platform (the ladder ends at its open town-side edge)
			part(sub, "Deck", Vector3.new(9, 0.8, 9), base * CFrame.new(0, h, 0), WOOD)
			-- rails on three sides (the ladder side stays open)
			part(sub, "Rail", Vector3.new(9, 0.4, 0.4), base * CFrame.new(0, h + 3, 4.3), DARK)
			part(sub, "Rail", Vector3.new(0.4, 0.4, 9), base * CFrame.new(-4.3, h + 3, 0), DARK)
			part(sub, "Rail", Vector3.new(0.4, 0.4, 9), base * CFrame.new(4.3, h + 3, 0), DARK)
			-- the ladder on the town side, from the water to the platform
			local ladder = Instance.new("TrussPart")
			ladder.Name = "Ladder"
			ladder.Anchored = true
			ladder.Size = Vector3.new(2, h + 4, 2)
			ladder.CFrame = base * CFrame.new(0, (h + 4) / 2 - 4 + 0.4, -5.6)
			ladder.Color = DARK
			ladder.Material = Enum.Material.Wood
			ladder.Parent = sub
			-- a flag on a pole, seen from far (colour per place)
			part(sub, "Pole", Vector3.new(0.4, 10, 0.4), base * CFrame.new(3.6, h + 9, 3.6), DARK)
			local flag = part(sub, "Flag", Vector3.new(0.15, 2.2, 3.4), base * CFrame.new(3.6, h + 12.6, 5.3), FLAGS[(i - 1) % #FLAGS + 1], Enum.Material.Fabric)
			flag.CanCollide = false
			-- the note, nailed to the back rail, facing the ladder
			local board = part(sub, "Note", Vector3.new(2.4, 1.6, 0.2), base * CFrame.new(0, h + 2, 4.1), Color3.fromRGB(245, 235, 200), Enum.Material.SmoothPlastic)
			board.CanCollide = false
			local g = Instance.new("SurfaceGui")
			g.Face = Enum.NormalId.Front
			g.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
			g.PixelsPerStud = 20
			g.LightInfluence = 1
			g.Parent = board
			local l = Instance.new("TextLabel")
			l.BackgroundTransparency = 1
			l.Size = UDim2.fromScale(1, 1)
			l.Text = "📜"
			l.TextScaled = true
			l.Parent = g
			local prompt = Instance.new("ProximityPrompt")
			prompt.ActionText = "Read"
			prompt.ObjectText = `{entry.Icon} {info.Title}`
			prompt.KeyboardKeyCode = Enum.KeyCode.E
			prompt.MaxActivationDistance = 10
			prompt.RequiresLineOfSight = false
			prompt.Parent = board
			prompt.Triggered:Connect(function(player)
				local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
				if not root or (root.Position - board.Position).Magnitude > 14 then
					return
				end
				remote:FireClient(player, "Note", `{entry.Icon} {entry.Title}`, info.Text)
				if RaftService.GetPlayRaft(player) == raft and player:GetAttribute("InLobby") ~= true then
					raft:SetAttribute("Note_" .. entry.Name, true)
				end
			end)
			sub.Parent = m
		end
	end
	m.Parent = folder
	built[raft] = m
end

function LookoutService.Init()
	folder = Instance.new("Folder")
	folder.Name = "Lookouts"
	folder.Parent = workspace
end

function LookoutService.Start()
	local remote = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("Explore") :: RemoteEvent -- ExploreService
	local rafts = workspace:WaitForChild("Rafts")
	local function clear(raft: Model)
		if built[raft] then
			built[raft]:Destroy()
			built[raft] = nil
		end
	end
	local function onRaft(raft: Instance)
		if not raft:IsA("Model") then
			return
		end
		task.delay(1, build, raft, remote)
		raft:GetAttributeChangedSignal("TownX"):Connect(function()
			clear(raft)
			task.delay(0.5, build, raft, remote)
		end)
		raft.AncestryChanged:Connect(function()
			if not raft.Parent then
				clear(raft)
			end
		end)
	end
	rafts.ChildAdded:Connect(onRaft)
	for _, r in rafts:GetChildren() do
		onRaft(r)
	end
end

return LookoutService
