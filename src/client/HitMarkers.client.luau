--!strict
-- Hit markers (HitMarkerService): the damage you did pops up where you hit and floats away. Screen UI placed over
-- the world point every frame (BillboardGuis don't show in Studio test captures; see lessons.md).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local player = Players.LocalPlayer
local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local FightSfx = require(script.Parent:WaitForChild("FightSfx"))
local WaterFx = require(script.Parent:WaitForChild("WaterFx"))
local remote = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("HitMarker") :: RemoteEvent

local gui = Instance.new("ScreenGui")
gui.Name = "HitMarkers"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = true
gui.DisplayOrder = 5
gui.Parent = player:WaitForChild("PlayerGui")

type Pop = { label: TextLabel, at: Vector3, born: number, drift: Vector2, size: number }
local pops: { Pop } = {}
local LIFE = 0.9

-- weapon tiers: plain spear yellow, then orange, red, purple (Config.GEAR_WEAPONS Power 1.3 .. 3.3)
local function tierColor(power: number): Color3
	if power >= 3 then
		return Color3.fromRGB(215, 120, 255)
	elseif power >= 2.3 then
		return Color3.fromRGB(255, 90, 90)
	elseif power >= 1.8 then
		return Color3.fromRGB(255, 160, 60)
	end
	return Color3.fromRGB(255, 236, 120)
end

remote.OnClientEvent:Connect(function(at: any, what: any, icon: any, power: any, weak: any)
	if typeof(at) ~= "Vector3" then
		return
	end
	if what == "💦" then -- a Water Cannon blast: a real water splash, not an emoji (boss: "bad emoji tear drops")
		WaterFx.Splash(at, 0.45)
		return
	end
	local label = Instance.new("TextLabel")
	label.AnchorPoint = Vector2.new(0.5, 0.5)
	label.Size = UDim2.fromOffset(180, 50)
	label.RichText = true
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.FredokaOne
	label.TextSize = 30
	local p = if typeof(power) == "number" then power else 1
	label.TextColor3 = if typeof(what) == "number" then tierColor(p) else Color3.fromRGB(140, 255, 160)
	label.TextStrokeColor3 = Color3.fromRGB(60, 20, 0)
	label.TextStrokeTransparency = 0.1
	local isWeak = weak == true and typeof(what) == "number"
	if isWeak then
		-- a weak-spot hit (WEAK_SPOTS): gold, bigger, a 💥 and the bright sting, so kids notice "that spot hurts it"
		label.TextColor3 = Config.WEAK_SPOTS.MarkerColor
		label.TextStrokeColor3 = Color3.fromRGB(150, 40, 0)
		FightSfx.Cue("HitCrit", at)
	elseif typeof(what) == "number" and what >= Config.FIGHT_SFX.CritDamage then
		FightSfx.Cue("HitCrit", at) -- a big number: a bright music hit on top of the thud
	end
	if typeof(what) == "number" then
		local n = tostring(math.floor(what + 0.5))
		if isWeak then
			label.Text = `<font size="26">💥</font> {n}`
		else
			label.Text = if typeof(icon) == "string" and icon ~= "" then `<font size="22">{icon}</font> {n}` else n
		end
	else
		label.Text = tostring(what)
	end
	label.Parent = gui
	local size = if typeof(what) == "number" then math.clamp(24 + p * 6, 26, 46) else 30
	if isWeak then
		size *= Config.WEAK_SPOTS.MarkerScale
		label.Size = UDim2.fromOffset(240, 70)
	end
	table.insert(pops, { label = label, at = at, born = os.clock(), drift = Vector2.new(math.random(-30, 30), 0), size = size })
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
		p.label.TextSize = p.size * pop
		p.label.Position = UDim2.fromOffset(v.X + p.drift.X * age, v.Y - 60 * age)
		local fade = math.clamp((age - 0.6) / 0.4, 0, 1)
		p.label.TextTransparency = fade
		p.label.TextStrokeTransparency = 0.1 + 0.9 * fade
	end
end)
