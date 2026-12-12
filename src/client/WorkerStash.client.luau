--!strict
-- The worker crate (WorkerStashService; brother A phone test 2026-12-12: "when you come back, they are like you have
-- materials"). Display only: the server decides what is in it.
--   over each crate: a count bubble "🟫 5 🧴 3" (raft attributes WStash_<Item>), "FULL" in gold when it is full
--   coming back to the raft: a short card with your helpers' faces and what they got (Remotes.WorkerStash "Back")
--   "Take": a toast with what went to the bench (Remotes.WorkerStash "Took")

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local Portrait = require(script.Parent:WaitForChild("Portrait"))
local Toast = require(script.Parent:WaitForChild("Toast"))
local Audio = require(script.Parent:WaitForChild("Audio"))

local S = (Config :: any).WORKER_STASH
local UI = (Config :: any).UI_PHONE
if not (S and S.Enabled) then
	return
end

local player = Players.LocalPlayer
local rafts = workspace:WaitForChild("Rafts")

local function line(get: (string) -> number): string
	local parts = {}
	for _, item in Config.SUPPLY_MATERIALS do
		local n = get(item)
		if n > 0 then
			table.insert(parts, `{S.Icons[item] or item} {n}`)
		end
	end
	return table.concat(parts, "  ")
end

-- The bubble over a crate ------------------------------------------------------------------------------------------

local function hookCrate(crate: Instance)
	if not crate:IsA("Model") then
		return
	end
	local raft = rafts:FindFirstChild(tostring(crate:GetAttribute("RaftName")))
	local body = crate:WaitForChild("Crate", 10) :: BasePart?
	if not raft or not body then
		return
	end
	local g = Instance.new("BillboardGui")
	g.Name = "CrateCount"
	g.Adornee = body
	g.Size = UDim2.fromOffset(200, 46)
	g.StudsOffset = Vector3.new(0, 3, 0)
	g.MaxDistance = 80
	g.LightInfluence = 0
	g.AlwaysOnTop = true
	g:SetAttribute("KeepBox", true) -- (UiStyle: keep the dark pill, the count reads over sea and sky)
	local pill = Instance.new("TextLabel")
	pill.AnchorPoint = Vector2.new(0.5, 0.5)
	pill.Position = UDim2.fromScale(0.5, 0.5)
	pill.Size = UDim2.fromScale(0, 1)
	pill.AutomaticSize = Enum.AutomaticSize.X
	pill.BackgroundColor3 = Color3.fromRGB(28, 26, 34)
	pill.BackgroundTransparency = 0.15
	pill.Font = Enum.Font.FredokaOne
	pill.TextSize = 26
	pill.TextColor3 = Color3.new(1, 1, 1)
	pill.Parent = g
	local pad = Instance.new("UIPadding")
	pad.PaddingLeft = UDim.new(0, 12)
	pad.PaddingRight = UDim.new(0, 12)
	pad.Parent = pill
	Instance.new("UICorner", pill).CornerRadius = UDim.new(0.5, 0)
	local edge = Instance.new("UIStroke")
	edge.Thickness = 3
	edge.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	edge.Parent = pill
	g.Parent = player:WaitForChild("PlayerGui")
	local scale = Instance.new("UIScale")
	scale.Parent = pill
	-- The same count painted on the crate's front (seen from the deck, like the bench's tally board).
	local side = Instance.new("SurfaceGui")
	side.Name = "CrateSide"
	side.Face = Enum.NormalId.Back -- the crate's front (+Z, the spawn-spot side)
	side.Adornee = body
	side.PixelsPerStud = 50
	side.LightInfluence = 0.4
	local sideText = Instance.new("TextLabel")
	sideText.BackgroundTransparency = 1
	sideText.Size = UDim2.fromScale(0.9, 0.5)
	sideText.Position = UDim2.fromScale(0.05, 0.25)
	sideText.Font = Enum.Font.FredokaOne
	sideText.TextScaled = true
	sideText.TextColor3 = Color3.fromRGB(255, 250, 235)
	sideText.TextStrokeTransparency = 0.2
	sideText.Parent = side
	side.Parent = g.Parent
	local last = -1
	local function paint()
		local total = tonumber(raft:GetAttribute("WStashTotal")) or 0
		local max = tonumber(raft:GetAttribute("WStashMax")) or S.Max
		g.Enabled = total > 0
		local full = total >= max
		pill.Text = line(function(item)
			return tonumber(raft:GetAttribute("WStash_" .. item)) or 0
		end) .. (if full then "  FULL" else "")
		sideText.Text = if total > 0 then pill.Text else "📦"
		edge.Color = if full then Color3.fromRGB(255, 205, 60) else Color3.fromRGB(255, 255, 255)
		if total > last and last >= 0 then -- a little bounce when something lands in it
			scale.Scale = 1.3
			TweenService:Create(scale, TweenInfo.new(0.35, Enum.EasingStyle.Back), { Scale = 1 }):Play()
		end
		last = total
	end
	paint()
	local conn = raft.AttributeChanged:Connect(function(attr)
		if attr == "WStashTotal" or attr == "WStashMax" or string.sub(attr, 1, 7) == "WStash_" then
			paint()
		end
	end)
	crate.AncestryChanged:Connect(function()
		if not crate:IsDescendantOf(workspace) then
			conn:Disconnect()
			g:Destroy()
			side:Destroy()
		end
	end)
end

for _, c in CollectionService:GetTagged("WorkerCrate") do
	task.spawn(hookCrate, c)
end
CollectionService:GetInstanceAddedSignal("WorkerCrate"):Connect(hookCrate)

-- "Look what we got!" when you come back -----------------------------------------------------------------------------

local gui = Instance.new("ScreenGui")
gui.Name = "WorkerBack"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = true
gui.DisplayOrder = 9
gui.Parent = player:WaitForChild("PlayerGui")

local function myRaft(): Instance?
	local leaderId = player:GetAttribute("CrewLeaderId")
	return (if typeof(leaderId) == "number" then rafts:FindFirstChild(`Raft_{leaderId}`) else nil)
		or rafts:FindFirstChild(`Raft_{player.UserId}`)
end

local function myHelpers(): { string }
	local raft = myRaft()
	local camps = workspace:FindFirstChild("Camps")
	local list = {}
	for _, crew in if camps and raft then camps:GetChildren() else {} do
		local who = crew:GetAttribute("Crew")
		if typeof(who) == "string" and crew:GetAttribute("RaftName") == (raft :: Instance).Name and #list < 3 then
			table.insert(list, who)
		end
	end
	return list
end

local card: Frame? = nil
local function showBack(gains: { [string]: number })
	if card then
		card:Destroy()
	end
	local faces = myHelpers()
	local f = Instance.new("Frame")
	f.Name = "WorkerBackCard"
	f.AnchorPoint = Vector2.new(0.5, 0)
	f.Position = UDim2.new(0.5, 0, 0, 64)
	f.Size = UDim2.fromOffset(math.max(300, 96 * #faces + 40), 168)
	f.BackgroundColor3 = Color3.fromRGB(28, 26, 34)
	f.BackgroundTransparency = 0.1
	f.Parent = gui
	card = f
	Instance.new("UICorner", f).CornerRadius = UDim.new(0, 18)
	local edge = Instance.new("UIStroke")
	edge.Color = Color3.fromRGB(255, 205, 60)
	edge.Thickness = 3
	edge.Parent = f
	local vp = workspace.CurrentCamera.ViewportSize
	local scale = Instance.new("UIScale")
	scale.Scale = if vp.Y < UI.ShortHeight then math.max(UI.InfoScaleMin, vp.Y / UI.InfoScaleDiv) else 1
	scale.Parent = f
	local row = Instance.new("Frame")
	row.BackgroundTransparency = 1
	row.Position = UDim2.fromOffset(0, 10)
	row.Size = UDim2.new(1, 0, 0, 84)
	row.Parent = f
	local lay = Instance.new("UIListLayout")
	lay.FillDirection = Enum.FillDirection.Horizontal
	lay.HorizontalAlignment = Enum.HorizontalAlignment.Center
	lay.Padding = UDim.new(0, 10)
	lay.Parent = row
	for _, who in faces do
		local pic = Instance.new("Frame")
		pic.Size = UDim2.fromOffset(84, 84)
		pic.BackgroundColor3 = Color3.fromRGB(150, 200, 235)
		pic.ClipsDescendants = true
		pic.Parent = row
		Instance.new("UICorner", pic).CornerRadius = UDim.new(0.2, 0)
		Portrait.Make(pic, who)
	end
	local words = Instance.new("TextLabel")
	words.BackgroundTransparency = 1
	words.Position = UDim2.fromOffset(10, 98)
	words.Size = UDim2.new(1, -20, 0, 30)
	words.Font = Enum.Font.FredokaOne
	words.TextSize = 26
	words.TextColor3 = Color3.fromRGB(255, 230, 120)
	words.Text = "We got stuff! 📦"
	words.Parent = f
	local got = Instance.new("TextLabel")
	got.BackgroundTransparency = 1
	got.Position = UDim2.fromOffset(10, 130)
	got.Size = UDim2.new(1, -20, 0, 30)
	got.Font = Enum.Font.FredokaOne
	got.TextSize = 26
	got.TextColor3 = Color3.new(1, 1, 1)
	got.Text = line(function(item)
		return gains[item] or 0
	end)
	got.Parent = f
	Audio.Play("Pickup")
	local pop = Instance.new("UIScale")
	pop.Scale = 0.6
	pop.Parent = row
	TweenService:Create(pop, TweenInfo.new(0.35, Enum.EasingStyle.Back), { Scale = 1 }):Play()
	task.delay(4.5, function()
		if card == f then
			card = nil
			f:Destroy()
		end
	end)
end

local event = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("WorkerStash") :: RemoteEvent
event.OnClientEvent:Connect(function(action: string, gains: any)
	if typeof(gains) ~= "table" then
		return
	end
	if action == "Back" then
		showBack(gains)
	elseif action == "Took" then
		local text = line(function(item)
			return tonumber(gains[item]) or 0
		end)
		if text ~= "" then
			Toast.Show(`+ {text} to the bench!`, 2)
			Audio.Play("Pickup")
		end
	end
end)
