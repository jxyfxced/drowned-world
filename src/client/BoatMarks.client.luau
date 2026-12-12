--!strict
-- BoatMarks: what each screen shows over the crew boats (brother A 2026-12-12: "each avatar sees logo of the boat over
-- the boat they bought no meters away distance, also other crew members see a arrow over the boat if they didn't buy
-- it, for random players it's no label just a boat ... alarm (icon too)"). Pictures only, no words, no distances.
--  * Over each boat (model attribute CrewId = its crew; BoatService): you bought it (it's in your bag) and it's your
--    crew's -> its icon in a white bubble; your crew's but not bought by you -> a bobbing yellow arrow; another crew's
--    -> nothing. Hidden while you sit in it.
--  * Prompts: another crew never sees Drive / Ride; "Pick" (Config.BOAT_THEFT) shows only to another crew's player
--    with a Lock Pick while the wheel is free. The server checks every try anyway.
--  * Coming home (Config.BOAT_RETURN): FadeOutAt / FadeInAt fade the boat out and in on this screen, with a splash.
--  * Theft: WarnAt = two beeps and a ⚠️ over the boat. AlarmUntil = siren, red/blue flashing lights and outline and a
--    🚨 over it for everyone within SeeStuds; the boat's own crew also get a big 🚨 on screen with an arrow that points
--    to the boat wherever they are.
--  * Boats per player (BoatService): the icon shows over the boat whose model attribute Owner is you. A kept stolen
--    boat (attribute Stolen) has a small 🔓 for its new crew, and its wheel needs Pick (a Lock Pick) every time; the
--    crew it was stolen from sees Pick on it too (that takes it back). Cards: 💔 + the boat when yours was kept by a
--    thief (player attribute BoatStolen_<kind>); a coin burst + 💰 (or the boat) when you got it back (BoatPay).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local WaterFx = require(script.Parent:WaitForChild("WaterFx"))
local Audio = require(script.Parent:WaitForChild("Audio"))
local ItemPop = require(script.Parent:WaitForChild("ItemPop")) :: any

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")
local T = Config.BOAT_THEFT
local R = Config.BOAT_RETURN
local INK = Color3.fromRGB(24, 22, 28)
local RED = Color3.fromRGB(255, 50, 50)
local BLUE = Color3.fromRGB(60, 130, 255)

local function round(gui: GuiObject)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0.5, 0)
	c.Parent = gui
end
local function stroke(gui: GuiObject, color: Color3, thick: number)
	local s = Instance.new("UIStroke")
	s.Color = color
	s.Thickness = thick
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	s.Parent = gui
end
local function icon(parent: Instance, text: string, size: number): TextLabel
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.Size = UDim2.fromScale(1, 1)
	l.Text = text
	l.TextScaled = true
	l.Font = Enum.Font.GothamBlack
	l.TextColor3 = Color3.new(1, 1, 1)
	l.TextSize = size
	l.Parent = parent
	return l
end

type Mark = {
	model: Model,
	hull: BasePart?,
	gui: BillboardGui, -- owner icon / crew arrow
	bubble: Frame,
	arrow: TextLabel,
	lock: TextLabel, -- 🔓 on a kept stolen boat (its new crew)
	alarmGui: BillboardGui, -- 🚨 / ⚠️ for everyone near
	alarmIcon: TextLabel,
	siren: Sound?,
	light: PointLight?,
	glow: Highlight?,
	warnUntil: number,
	fading: boolean,
}
local marks: { [Model]: Mark } = {}

local function myCrew(): any
	return player:GetAttribute("CrewId")
end
local function isCrew(m: Model): boolean
	local c = m:GetAttribute("CrewId")
	return c ~= nil and c == myCrew()
end
local function bought(m: Model): boolean
	return m:GetAttribute("Owner") == player.UserId -- the boat you have out (BoatService)
end
local function sittingIn(m: Model): boolean
	local hum = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	local seat = hum and hum.SeatPart
	return seat ~= nil and seat:IsDescendantOf(m)
end

-- Prompts for this screen: Drive / Ride only for the crew; Pick only for other crews with a Lock Pick.
local hidden: { [ProximityPrompt]: boolean } = setmetatable({}, { __mode = "k" }) :: any -- Drive / Ride I switched off
local function promptRule(m: Model)
	local crew = isCrew(m)
	local other = m:GetAttribute("CrewId") ~= nil and not crew -- another crew's boat (nil = not known yet)
	local hot = m:GetAttribute("Stolen") == true -- kept by a thief: its wheel needs a Lock Pick, even for its crew
	local driver = m:FindFirstChild("DriverSeat") :: VehicleSeat?
	for _, s in m:GetChildren() do
		if s:IsA("Seat") or s:IsA("VehicleSeat") then
			for _, name in { "DrivePrompt", "RidePrompt" } do
				local p = s:FindFirstChild(name) :: ProximityPrompt?
				if p and (other or (hot and name == "DrivePrompt")) and p.Enabled then
					p.Enabled = false -- local only; the server never seats another crew there anyway
					hidden[p] = true
				elseif p and not other and not (hot and name == "DrivePrompt") and hidden[p] then
					hidden[p] = nil -- my crew now (it just got its CrewId, or I joined): back to what the seat says
					p.Enabled = (s :: Seat).Occupant == nil and not sittingIn(m)
				end
			end
		end
	end
	local pick = driver and driver:FindFirstChild("PickPrompt") :: ProximityPrompt?
	if pick and driver then
		local want = (not crew or hot) and m:GetAttribute("CrewId") ~= nil and ((player:GetAttribute("Item_LockPick") :: number?) or 0) > 0
			and driver.Occupant == nil
		if pick.Enabled ~= want then
			pick.Enabled = want
		end
	end
end

local function makeMark(m: Model): Mark
	local hull = m.PrimaryPart
	local gui = Instance.new("BillboardGui")
	gui.Name = "BoatMark"
	gui.Size = UDim2.fromOffset(46, 46)
	gui.StudsOffsetWorldSpace = Vector3.new(0, 6, 0)
	gui.AlwaysOnTop = true
	gui.LightInfluence = 0
	gui.ResetOnSpawn = false
	gui.Adornee = hull
	gui.Enabled = false
	gui.Parent = playerGui
	local bubble = Instance.new("Frame")
	bubble.Size = UDim2.fromScale(1, 1)
	bubble.BackgroundColor3 = Color3.new(1, 1, 1)
	round(bubble)
	stroke(bubble, INK, 3)
	bubble.Parent = gui
	local info = (Config.BOATS :: any)[m:GetAttribute("Boat")]
	local logo = icon(bubble, if info then info.Icon else "🚤", 30)
	logo.Size = UDim2.fromScale(0.78, 0.78)
	logo.Position = UDim2.fromScale(0.11, 0.11)
	local arrow = icon(gui, "▼", 40)
	local lock = icon(gui, "🔓", 22)
	lock.Size = UDim2.fromOffset(24, 24)
	lock.Position = UDim2.new(1, -6, 0, -10)
	lock.Visible = false
	arrow.TextColor3 = Color3.fromRGB(255, 215, 60)
	arrow.TextStrokeColor3 = INK
	arrow.TextStrokeTransparency = 0
	local alarmGui = Instance.new("BillboardGui")
	alarmGui.Name = "BoatAlarm"
	alarmGui.Size = UDim2.fromOffset(60, 60)
	alarmGui.StudsOffsetWorldSpace = Vector3.new(0, 9, 0)
	alarmGui.AlwaysOnTop = true
	alarmGui.LightInfluence = 0
	alarmGui.MaxDistance = T.SeeStuds
	alarmGui.ResetOnSpawn = false
	alarmGui.Adornee = hull
	alarmGui.Enabled = false
	alarmGui.Parent = playerGui
	local alarmIcon = icon(alarmGui, "🚨", 50)
	return { model = m, hull = hull, gui = gui, bubble = bubble, arrow = arrow, lock = lock, alarmGui = alarmGui, alarmIcon = alarmIcon, siren = nil, light = nil, glow = nil, warnUntil = 0, fading = false }
end

local function setFade(mk: Mark, alpha: number)
	for _, d in mk.model:GetDescendants() do
		if d:IsA("BasePart") or d:IsA("Decal") then
			(d :: any).LocalTransparencyModifier = alpha
		end
	end
end

local function beep(mk: Mark)
	local hull = mk.hull
	if not hull then
		return
	end
	for i = 0, 1 do
		task.delay(i * 0.35, function()
			local s = Instance.new("Sound")
			s.SoundId = T.BeepSound
			s.Volume = 1
			s.PlaybackSpeed = 1.25
			s.RollOffMaxDistance = 120
			s.SoundGroup = Audio.Group("Sfx")
			s.Parent = hull
			s:Play()
			s.Ended:Once(function()
				s:Destroy()
			end)
		end)
	end
end

local function alarmOn(mk: Mark, on: boolean)
	local hull = mk.hull
	if on and hull then
		if not mk.siren then
			local s = Instance.new("Sound")
			s.SoundId = T.SirenSound
			s.Looped = true
			s.Volume = 1
			s.RollOffMinDistance = 15
			s.RollOffMaxDistance = T.SeeStuds
			s.SoundGroup = Audio.Group("Sfx")
			s.Parent = hull
			s:Play()
			mk.siren = s
			local l = Instance.new("PointLight")
			l.Range = 22
			l.Brightness = 4
			l.Color = RED
			l.Parent = hull
			mk.light = l
			local h = Instance.new("Highlight")
			h.FillTransparency = 0.6
			h.OutlineTransparency = 0
			h.DepthMode = Enum.HighlightDepthMode.Occluded
			h.Adornee = mk.model
			h.Parent = mk.model
			mk.glow = h
		end
	elseif mk.siren then
		for _, x in { mk.siren, mk.light, mk.glow } :: { Instance? } do
			if x then
				x:Destroy()
			end
		end
		mk.siren, mk.light, mk.glow = nil, nil, nil
	end
end

local function drop(m: Model)
	local mk = marks[m]
	if mk then
		marks[m] = nil
		alarmOn(mk, false)
		mk.gui:Destroy()
		mk.alarmGui:Destroy()
	end
end

local function add(m: Instance)
	if not m:IsA("Model") or m:GetAttribute("Boat") == nil or marks[m] then
		return
	end
	if not m.PrimaryPart then
		m:GetPropertyChangedSignal("PrimaryPart"):Wait()
	end
	local mk = makeMark(m)
	marks[m] = mk
	m:GetAttributeChangedSignal("WarnAt"):Connect(function()
		mk.warnUntil = os.clock() + 2
		beep(mk)
	end)
	for _, name in { "FadeOutAt", "FadeInAt" } do
		m:GetAttributeChangedSignal(name):Connect(function()
			local hull = mk.hull
			if hull then
				WaterFx.Splash(hull.Position, 0.6, false)
			end
		end)
	end
	-- keep the prompt rule when the server changes a prompt (someone got in or out)
	for _, d in m:GetDescendants() do
		if d:IsA("ProximityPrompt") then
			d:GetPropertyChangedSignal("Enabled"):Connect(function()
				promptRule(m)
			end)
		end
	end
	m.AncestryChanged:Connect(function()
		if not m:IsDescendantOf(workspace) then
			drop(m)
		end
	end)
	promptRule(m)
end

-- The crew's screen alarm: a big 🚨 on the right side with an arrow round it that points at the boat.
local screen = Instance.new("ScreenGui")
screen.Name = "BoatAlarmHud"
screen.ResetOnSpawn = false
screen.IgnoreGuiInset = true
screen.DisplayOrder = 6
screen.Parent = playerGui
local hudIcon = Instance.new("Frame")
hudIcon.AnchorPoint = Vector2.new(0.5, 0.5)
hudIcon.Position = UDim2.new(1, -84, 0.45, 0) -- right side, middle: clear of the top bar and the home button
hudIcon.Size = UDim2.fromOffset(78, 78)
hudIcon.BackgroundColor3 = RED
round(hudIcon)
stroke(hudIcon, Color3.new(1, 1, 1), 4)
hudIcon.Visible = false
hudIcon.Parent = screen
local hudSiren = icon(hudIcon, "🚨", 48)
hudSiren.Size = UDim2.fromScale(0.75, 0.75)
hudSiren.Position = UDim2.fromScale(0.125, 0.125)
local hudBoat = Instance.new("TextLabel") -- which boat: its icon, small, under the siren
hudBoat.BackgroundTransparency = 1
hudBoat.AnchorPoint = Vector2.new(0.5, 0)
hudBoat.Position = UDim2.new(0.5, 0, 1, 4)
hudBoat.Size = UDim2.fromOffset(34, 34)
hudBoat.TextScaled = true
hudBoat.Text = ""
hudBoat.Parent = hudIcon
local hudArrow = Instance.new("TextLabel")
hudArrow.BackgroundTransparency = 1
hudArrow.AnchorPoint = Vector2.new(0.5, 0.5)
hudArrow.Size = UDim2.fromOffset(40, 40)
hudArrow.Text = "▲"
hudArrow.TextScaled = true
hudArrow.Font = Enum.Font.GothamBlack
hudArrow.TextColor3 = Color3.fromRGB(255, 215, 60)
hudArrow.TextStrokeColor3 = INK
hudArrow.TextStrokeTransparency = 0
hudArrow.Visible = false
hudArrow.Parent = screen

local folder = workspace:WaitForChild("Boats")
folder.ChildAdded:Connect(function(c)
	task.spawn(add, c)
end)
for _, c in folder:GetChildren() do
	task.spawn(add, c)
end
-- the rule changes when my crew, my bag (a Lock Pick, a boat) or the boat's crew change: re-check now and then
task.spawn(function()
	while true do
		for m in marks do
			promptRule(m)
		end
		task.wait(0.5)
	end
end)

RunService.RenderStepped:Connect(function()
	local now = workspace:GetServerTimeNow()
	local clock = os.clock()
	local camera = workspace.CurrentCamera
	local flash = math.floor(clock * 4) % 2 == 0
	local hudBoatModel: Model? = nil
	for m, mk in marks do
		local crew = isCrew(m)
		local inIt = sittingIn(m)
		-- fade (coming home)
		local out = m:GetAttribute("FadeOutAt")
		local back = m:GetAttribute("FadeInAt")
		local alpha = 0
		if typeof(out) == "number" and now - out < 5 then
			if typeof(back) == "number" and back >= out then
				alpha = 1 - math.clamp((now - back) / R.FadeSeconds, 0, 1)
			else
				alpha = math.clamp((now - out) / R.FadeSeconds, 0, 1)
			end
		end
		if alpha > 0 or mk.fading then
			setFade(mk, alpha)
			mk.fading = alpha > 0
		end
		-- owner icon / crew arrow
		local showOwner = crew and bought(m)
		mk.gui.Enabled = crew and not inIt and alpha < 0.5
		mk.bubble.Visible = showOwner
		mk.arrow.Visible = not showOwner
		mk.lock.Visible = m:GetAttribute("Stolen") == true
		if not showOwner then
			mk.arrow.Position = UDim2.fromOffset(0, math.sin(clock * 4) * 5)
		end
		-- alarm
		local alarmUntil = m:GetAttribute("AlarmUntil")
		local alarm = typeof(alarmUntil) == "number" and now < alarmUntil
		alarmOn(mk, alarm)
		if alarm then
			if mk.light then
				mk.light.Color = if flash then RED else BLUE
			end
			if mk.glow then
				mk.glow.FillColor = if flash then RED else BLUE
				mk.glow.OutlineColor = if flash then RED else BLUE
			end
			mk.alarmIcon.Text = "🚨"
			mk.alarmIcon.Size = UDim2.fromScale(if flash then 1 else 0.8, if flash then 1 else 0.8)
			mk.alarmIcon.Position = UDim2.fromScale(if flash then 0 else 0.1, if flash then 0 else 0.1)
			if crew and m:GetAttribute("Thief") ~= player.UserId then
				hudBoatModel = m
			end
		else
			mk.alarmIcon.Text = "⚠️"
			mk.alarmIcon.Size = UDim2.fromScale(0.8, 0.8)
			mk.alarmIcon.Position = UDim2.fromScale(0.1, 0.1)
		end
		mk.alarmGui.Enabled = alarm or clock < mk.warnUntil
	end
	-- the crew's own alarm on screen, wherever they are
	local target = hudBoatModel
	hudIcon.Visible = target ~= nil
	hudArrow.Visible = false
	if target and camera then
		local info = (Config.BOATS :: any)[target:GetAttribute("Boat")]
		hudBoat.Text = if info then info.Icon else ""
		local pulse = 1 + 0.12 * math.sin(clock * 10)
		hudIcon.Size = UDim2.fromOffset(78 * pulse, 78 * pulse)
		local hull = target.PrimaryPart
		if hull then
			local rel = camera.CFrame:PointToObjectSpace(hull.Position)
			local flat = Vector2.new(rel.X, -rel.Z)
			if flat.Magnitude > 0.1 then
				local a = math.atan2(flat.X, flat.Y) -- 0 = straight ahead = up on screen
				hudArrow.Visible = true
				hudArrow.Rotation = math.deg(a)
				hudArrow.Position = UDim2.new(1, -84 + math.sin(a) * 60, 0.45, -math.cos(a) * 60)
			end
		end
	end
end)

-- Cards for my own boats: 💔 + the boat when a thief kept it (I may make that kind again); a coin burst and 💰 (or the
-- boat itself) when my crew took it back. Pictures only, a few seconds, top middle.
local card = Instance.new("Frame")
card.Name = "BoatCard"
card.AnchorPoint = Vector2.new(0.5, 0)
card.Position = UDim2.new(0.5, 0, 0, 90)
card.Size = UDim2.fromOffset(150, 70)
card.BackgroundColor3 = Color3.new(1, 1, 1)
card.Visible = false
card.Parent = screen
local cardCorner = Instance.new("UICorner")
cardCorner.CornerRadius = UDim.new(0, 18)
cardCorner.Parent = card
stroke(card, INK, 4)
local cardText = icon(card, "", 40)
cardText.TextColor3 = INK
cardText.Size = UDim2.new(1, -16, 1, -12)
cardText.Position = UDim2.fromOffset(8, 6)
local cardShown = 0
local function showCard(text: string)
	cardShown += 1
	local mine = cardShown
	cardText.Text = text
	card.Visible = true
	task.delay(4, function()
		if cardShown == mine then
			card.Visible = false
		end
	end)
end
player.AttributeChanged:Connect(function(attribute)
	if attribute:sub(1, 11) == "BoatStolen_" and player:GetAttribute(attribute) == true then
		local info = (Config.BOATS :: any)[attribute:sub(12)]
		showCard(`💔 {if info then info.Icon else "🚤"}`)
	elseif attribute == "BoatPay" then
		local item, at, n = ItemPop.Parse(player:GetAttribute("BoatPay"))
		if item and at then
			ItemPop.Show(item, at, n)
			local info = (Config.BOATS :: any)[item]
			showCard(if info then `✅ {info.Icon}` else `💰 {n}`)
		end
	end
end)
