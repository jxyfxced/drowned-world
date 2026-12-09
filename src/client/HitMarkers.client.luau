--!strict
-- Hit markers (HitMarkerService): the damage you did pops up where you hit and floats away. Screen UI placed over
-- the world point every frame (BillboardGuis don't show in Studio test captures; see lessons.md).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local player = Players.LocalPlayer
local remote = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("HitMarker") :: RemoteEvent

local gui = Instance.new("ScreenGui")
gui.Name = "HitMarkers"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = true
gui.DisplayOrder = 5
gui.Parent = player:WaitForChild("PlayerGui")

type Pop = { label: TextLabel, at: Vector3, born: number, drift: Vector2 }
local pops: { Pop } = {}
local LIFE = 0.9

remote.OnClientEvent:Connect(function(at: any, what: any)
	if typeof(at) ~= "Vector3" then
		return
	end
	local label = Instance.new("TextLabel")
	label.AnchorPoint = Vector2.new(0.5, 0.5)
	label.Size = UDim2.fromOffset(120, 40)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.FredokaOne
	label.TextSize = 30
	label.TextColor3 = if typeof(what) == "number" then Color3.fromRGB(255, 236, 120) else Color3.fromRGB(140, 255, 160)
	label.TextStrokeColor3 = Color3.fromRGB(60, 20, 0)
	label.TextStrokeTransparency = 0.1
	label.Text = if typeof(what) == "number" then tostring(math.floor(what + 0.5)) else tostring(what)
	label.Parent = gui
	table.insert(pops, { label = label, at = at, born = os.clock(), drift = Vector2.new(math.random(-30, 30), 0) })
end)

RunService.RenderStepped:Connect(function()
	local cam = workspace.CurrentCamera
	local now = os.clock()
	for i = #pops, 1, -1 do
		local p = pops[i]
		local age = (now - p.born) / LIFE
		if age >= 1 then
			p.label:Destroy()
			table.remove(pops, i)
			continue
		end
		local v, onScreen = cam:WorldToViewportPoint(p.at)
		p.label.Visible = onScreen
		local pop = if age < 0.15 then 0.6 + age / 0.15 * 0.6 else 1.2 - math.min(0.2, (age - 0.15))
		p.label.TextSize = 30 * pop
		p.label.Position = UDim2.fromOffset(v.X + p.drift.X * age, v.Y - 60 * age)
		local fade = math.clamp((age - 0.6) / 0.4, 0, 1)
		p.label.TextTransparency = fade
		p.label.TextStrokeTransparency = 0.1 + 0.9 * fade
	end
end)
