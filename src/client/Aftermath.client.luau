--!strict
-- What the fights leave behind, on screen (A-AI 2026-12-11; server: AftermathService, tunables Config.AFTERMATH).
-- Display only: the server decides everything.
--   * A saucer falling (Model "Falling"): moved here along a burning arc to its crash spot, tumbling; the camera
--     follows it down for a moment (any key or tap ends the look), then a boom and a splash.
--   * Crash sites: glowing bits bob and spin, floating shingles bob, the site-3 beam pulses (one RenderStepped loop,
--     only within AnimRange; LiteMode: half the range, every other frame).
--   * Pins (Parts "Pin"/"RigPin" for your crew): a floating badge, hidden up close.
--   * Rooms (aid room, stadium gate): a 🔒 over a shut door; when it opens a clang, sparkles, a quick camera look at
--     it and a "go here" cue. Crates you can open glow. Other crews' prompts never show for you.
--   * "Loot": what you got pops out where you got it.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local Audio = require(script.Parent:WaitForChild("Audio"))
local EdgeWarn = require(script.Parent:WaitForChild("EdgeWarn"))
local ItemPop = require(script.Parent:WaitForChild("ItemPop"))

local C = Config.AFTERMATH
if not C.Enabled then
	return
end

local player = Players.LocalPlayer
local remote = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("Aftermath") :: RemoteEvent
local folder = workspace:WaitForChild("Aftermath")

local CYAN = Color3.fromRGB(90, 235, 255)
local GOLD = Color3.fromRGB(255, 205, 60)

local function myRaftName(): string
	local leaderId = player:GetAttribute("CrewLeaderId")
	return `Raft_{if typeof(leaderId) == "number" then leaderId else player.UserId}`
end

local function myPosition(): Vector3?
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	return if root and root:IsA("BasePart") then root.Position else nil
end

local function ownerOf(inst: Instance): string?
	local node: Instance? = inst
	while node and node ~= folder do
		local name = node:GetAttribute("RaftName")
		if typeof(name) == "string" then
			return name
		end
		node = node.Parent
	end
	return nil
end

-- A round glowing badge floating over a part.
local function badge(adornee: BasePart, icon: string, color: Color3, px: number, offset: Vector3): BillboardGui
	local g = Instance.new("BillboardGui")
	g.Name = "AftermathBadge"
	g.Adornee = adornee
	g.AlwaysOnTop = true
	g.LightInfluence = 0
	g.MaxDistance = 2500
	g.Size = UDim2.fromOffset(px, px)
	g.StudsOffsetWorldSpace = offset
	g.ResetOnSpawn = false
	local f = Instance.new("Frame")
	f.AnchorPoint = Vector2.new(0.5, 0.5)
	f.Position = UDim2.fromScale(0.5, 0.5)
	f.Size = UDim2.fromScale(1, 1)
	f.BackgroundColor3 = color
	f.Parent = g
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(1, 0)
	corner.Parent = f
	local stroke = Instance.new("UIStroke")
	stroke.Color = Color3.new(1, 1, 1)
	stroke.Thickness = 3
	stroke.Parent = f
	local t = Instance.new("TextLabel")
	t.BackgroundTransparency = 1
	t.AnchorPoint = Vector2.new(0.5, 0.5)
	t.Position = UDim2.fromScale(0.5, 0.5)
	t.Size = UDim2.fromScale(0.75, 0.75)
	t.TextScaled = true
	t.Font = Enum.Font.GothamBold
	t.Text = icon
	t.Parent = f
	g.Parent = player:WaitForChild("PlayerGui")
	return g
end

-- A quick camera look at a point (or a moving thing), then back. Any key or tap ends it early. Never in a cutscene.
local glancing = false
local function glance(target: () -> Vector3?, seconds: number)
	if glancing or player:GetAttribute("InCutscene") ~= nil or player:GetAttribute("InLobby") == true then
		return
	end
	local cam = workspace.CurrentCamera
	if not cam or cam.CameraType ~= Enum.CameraType.Custom then
		return
	end
	local first = target()
	if not first then
		return
	end
	glancing = true
	local start = cam.CFrame
	local done = false
	local conn = UserInputService.InputBegan:Connect(function(input)
		if input.UserInputType ~= Enum.UserInputType.MouseMovement then
			done = true
		end
	end)
	cam.CameraType = Enum.CameraType.Scriptable
	local t0 = os.clock()
	while not done and os.clock() - t0 < seconds and player:GetAttribute("InCutscene") == nil do
		local at = target()
		if not at then
			break
		end
		local k = math.clamp((os.clock() - t0) / 0.6, 0, 1)
		local want = CFrame.lookAt(start.Position, at)
		cam.CFrame = start:Lerp(want, k * k * (3 - 2 * k))
		task.wait()
	end
	conn:Disconnect()
	if player:GetAttribute("InCutscene") == nil then
		local back = TweenService:Create(cam, TweenInfo.new(0.45, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut), { CFrame = start })
		back:Play()
		back.Completed:Wait()
		if cam.CameraType == Enum.CameraType.Scriptable then
			cam.CameraType = Enum.CameraType.Custom
		end
	end
	glancing = false
end

-- Falling saucers -------------------------------------------------------------------------------------------------

type Fall = { model: Model, parts: { BasePart }, offsets: { CFrame }, from: CFrame, to: Vector3, t0: number, secs: number, spin: Vector3 }
local falls: { [Model]: Fall } = {}

local function fallPose(f: Fall, now: number): CFrame
	local k = math.clamp((now - f.t0) / f.secs, 0, 1)
	local p0 = f.from.Position
	-- a burning arc: out and down, faster at the end
	local flatP = p0:Lerp(f.to, k)
	local y = p0.Y + (f.to.Y - p0.Y) * (k * k) + math.sin(k * math.pi) * 14
	return CFrame.new(flatP.X, y, flatP.Z) * CFrame.Angles(f.spin.X * k * 6, f.spin.Y * k * 9, f.spin.Z * k * 6)
end

local function trackFall(m: Instance)
	if not m:IsA("Model") or m.Name ~= "Falling" or falls[m] then
		return
	end
	local to = m:GetAttribute("FallTo")
	local t0 = m:GetAttribute("FallStart")
	local secs = m:GetAttribute("FallSeconds")
	if typeof(to) ~= "Vector3" or typeof(t0) ~= "number" or typeof(secs) ~= "number" then
		return
	end
	local from = m:GetPivot()
	local f: Fall = { model = m, parts = {}, offsets = {}, from = from, to = to, t0 = t0, secs = secs, spin = Vector3.new(0.5, 1, -0.4) }
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") then
			table.insert(f.parts, d)
			table.insert(f.offsets, from:ToObjectSpace(d.CFrame))
		end
	end
	falls[m] = f
	local me = myPosition()
	if me and (me - from.Position).Magnitude < 700 then
		Audio.Play("Whoosh", from.Position, 0.6)
	end
	if m:GetAttribute("RaftName") == myRaftName() then
		task.spawn(glance, function()
			return if m.Parent then fallPose(f, workspace:GetServerTimeNow()).Position else nil
		end, math.min(secs, 3.2))
	end
end

-- Crash sites -----------------------------------------------------------------------------------------------------

type Mover = { part: BasePart, base: CFrame, phase: number, kind: string }
type Site = { model: Model, center: Vector3, movers: { Mover } }
local siteList: { [Model]: Site } = {}

local function addMover(s: Site, d: Instance)
	if not d:IsA("BasePart") then
		return
	end
	local bit = d:GetAttribute("Bit")
	local bob = d:GetAttribute("Bob")
	if typeof(bit) == "number" then
		table.insert(s.movers, { part = d, base = d.CFrame, phase = bit, kind = "Bit" })
	elseif typeof(bob) == "number" then
		table.insert(s.movers, { part = d, base = d.CFrame, phase = bob, kind = "Bob" })
	elseif d:GetAttribute("Pulse") == true then
		table.insert(s.movers, { part = d, base = d.CFrame, phase = 0, kind = "Pulse" })
	end
end

local function trackSite(m: Instance)
	if not m:IsA("Model") or siteList[m] then
		return
	end
	local pivot = m:GetPivot().Position
	local s: Site = { model = m, center = pivot, movers = {} }
	for _, d in m:GetDescendants() do
		addMover(s, d)
	end
	m.DescendantAdded:Connect(function(d)
		addMover(s, d)
	end)
	if workspace:GetAttribute("LiteMode") == true then
		for _, d in m:GetDescendants() do
			if d:IsA("ParticleEmitter") then
				d.Rate *= 0.5
			end
		end
	end
	siteList[m] = s
end

-- Pins, rooms, prompts --------------------------------------------------------------------------------------------

type Pin = { part: BasePart, gui: BillboardGui }
local pins: { [BasePart]: Pin } = {}

local function trackPin(p: Instance)
	if not p:IsA("BasePart") or pins[p] or (p.Name ~= "Pin" and p.Name ~= "RigPin") then
		return
	end
	if p:GetAttribute("RaftName") ~= myRaftName() then
		return
	end
	local icon = p:GetAttribute("Icon")
	local color = if icon == "👽" then CYAN elseif icon == "☄️" then Color3.fromRGB(255, 120, 60) else GOLD
	pins[p] = { part = p, gui = badge(p, if typeof(icon) == "string" then icon else "❗", color, 44, Vector3.zero) }
end

local function untrackPin(p: Instance)
	local pin = if p:IsA("BasePart") then pins[p] else nil
	if pin then
		pin.gui:Destroy()
		pins[p :: BasePart] = nil
	end
end

local function watchPrompt(pr: ProximityPrompt)
	local function check()
		if not pr.Enabled then
			return
		end
		local owner = ownerOf(pr)
		local room = pr:FindFirstAncestorWhichIsA("Model")
		while room and room.Parent ~= folder do
			room = room:FindFirstAncestorWhichIsA("Model")
		end
		local shut = pr:GetAttribute("NeedsOpen") == true and room ~= nil and room:GetAttribute("Open") ~= true
		if (owner and owner ~= myRaftName()) or shut then
			pr.Enabled = false -- local only; the server checks again anyway
		end
	end
	pr:GetPropertyChangedSignal("Enabled"):Connect(check)
	check()
end

type RoomView = { model: Model, lock: BillboardGui?, glows: { Highlight }, conns: { RBXScriptConnection } }
local roomViews: { [Model]: RoomView } = {}

local function refreshRoom(r: RoomView, announce: boolean)
	local mine = r.model:GetAttribute("RaftName") == myRaftName()
	local open = r.model:GetAttribute("Open") == true
	local gate = r.model:FindFirstChild("Gate", true)
	if mine and not open and gate and gate:IsA("BasePart") and not r.lock then
		local g = badge(gate, "🔒", Color3.fromRGB(70, 70, 80), 34, Vector3.new(0, 2, -1))
		g.AlwaysOnTop = false
		g.MaxDistance = 90
		r.lock = g
	end
	if r.lock and (open or not mine) then
		r.lock:Destroy()
		r.lock = nil
	end
	-- crates you can open glow gold
	for _, h in r.glows do
		h:Destroy()
	end
	table.clear(r.glows)
	if mine and open then
		for _, d in r.model:GetDescendants() do
			if d:IsA("Model") and d.Name == "Crate" and d:GetAttribute("Opened") ~= true then
				local h = Instance.new("Highlight")
				h.FillColor = GOLD
				h.FillTransparency = 0.6
				h.OutlineColor = Color3.fromRGB(255, 240, 160)
				h.DepthMode = Enum.HighlightDepthMode.Occluded
				h.Adornee = d
				h.Parent = d
				table.insert(r.glows, h)
			end
		end
	end
	-- the board's Look prompt shows only once the door is open
	for _, d in r.model:GetDescendants() do
		if d:IsA("ProximityPrompt") and d:GetAttribute("NeedsOpen") == true and mine then
			d.Enabled = open
		end
	end
	if announce and mine and open and gate and gate:IsA("BasePart") then
		local at = gate.Position
		local me = myPosition()
		if me and (me - at).Magnitude < 260 then
			Audio.Play("Clang", at, 0.8)
			Audio.Play("Sparkle", at)
		end
	end
end

local function trackRoom(m: Instance)
	if not m:IsA("Model") or roomViews[m] then
		return
	end
	local r: RoomView = { model = m, lock = nil, glows = {}, conns = {} }
	roomViews[m] = r
	table.insert(r.conns, m:GetAttributeChangedSignal("Open"):Connect(function()
		refreshRoom(r, true)
	end))
	for _, d in m:GetDescendants() do
		if d:IsA("Model") and d.Name == "Crate" then
			table.insert(r.conns, d:GetAttributeChangedSignal("Opened"):Connect(function()
				refreshRoom(r, false)
			end))
		end
	end
	refreshRoom(r, false)
end

local function untrackRoom(m: Instance)
	local r = if m:IsA("Model") then roomViews[m] else nil
	if not r then
		return
	end
	roomViews[m :: Model] = nil
	for _, c in r.conns do
		c:Disconnect()
	end
	if r.lock then
		r.lock:Destroy()
	end
	for _, h in r.glows do
		h:Destroy()
	end
end

local function added(d: Instance)
	if d:IsA("ProximityPrompt") then
		watchPrompt(d)
	elseif d:IsA("BasePart") then
		trackPin(d)
	end
end

local function removed(d: Instance)
	if d:IsA("BasePart") then
		untrackPin(d)
	elseif d:IsA("Model") then
		falls[d] = nil
		siteList[d] = nil
		untrackRoom(d)
	end
end

local function child(m: Instance)
	if m.Name == "Falling" then
		trackFall(m)
	elseif CollectionService:HasTag(m, "CrashSite") or m.Name == "CrashSite" or m.Name == "AidDrop" then
		trackSite(m)
	elseif m.Name == "AidRoom" or m.Name == "StadiumGate" then
		trackRoom(m)
	end
end

for _, d in folder:GetDescendants() do
	added(d)
end
for _, m in folder:GetChildren() do
	child(m)
end
folder.DescendantAdded:Connect(added)
folder.DescendantRemoving:Connect(removed)
folder.ChildAdded:Connect(function(m)
	task.defer(child, m) -- its parts and attributes arrive with it
end)
player:GetAttributeChangedSignal("CrewLeaderId"):Connect(function()
	for p in pins do
		untrackPin(p)
	end
	for _, d in folder:GetDescendants() do
		added(d)
	end
	for _, r in roomViews do
		refreshRoom(r, false)
	end
end)

remote.OnClientEvent:Connect(function(kind: any, a: any, b: any)
	if kind == "Loot" and typeof(a) == "table" and typeof(b) == "Vector3" then
		Audio.Play(if #a > 2 then "Chest" else "Pickup", b)
		for i, l in a do
			if typeof(l) == "table" and typeof(l.item) == "string" and typeof(l.amount) == "number" then
				task.delay(i * 0.12, function()
					ItemPop.Show(l.item, b + Vector3.new(math.random(-15, 15) / 10, 0, math.random(-15, 15) / 10), l.amount)
				end)
			end
		end
	elseif kind == "Impact" and typeof(a) == "Vector3" then
		local me = myPosition()
		if me and (me - a).Magnitude < 900 then
			Audio.Play("Thunder", a, 1.4)
			Audio.Play("Splash", a, 0.5)
		end
		if b == myRaftName() then
			EdgeWarn.Show("CrashFell", { guide = true, icon = "☄️", color = Color3.fromRGB(255, 120, 60), at = function()
				return a
			end, near = 40, seconds = 8 })
		end
	elseif kind == "Opened" and typeof(a) == "string" and typeof(b) == "Vector3" then
		local at = b
		EdgeWarn.Show("RoomOpen" .. a, { guide = true, icon = "🎁", color = GOLD, at = function()
			return at
		end, near = 12, seconds = 20, sound = "LevelUp" })
		task.delay(3, function() -- after the win scene (wait for it to end, at most 25 s)
			local untilT = os.clock() + 25
			while player:GetAttribute("InCutscene") ~= nil and os.clock() < untilT do
				task.wait(0.5)
			end
			task.wait(0.8)
			glance(function()
				return at
			end, 2.4)
		end)
	end
end)

-- The one loop: falling saucers, bobbing bits, pulsing beam, hiding pins up close -----------------------------------

local frame = 0
local parts: { BasePart } = {}
local cfs: { CFrame } = {}
RunService.RenderStepped:Connect(function()
	frame += 1
	local lite = workspace:GetAttribute("LiteMode") == true
	local cam = workspace.CurrentCamera
	if not cam then
		return
	end
	local camPos = cam.CFrame.Position
	local now = os.clock()
	local serverNow = workspace:GetServerTimeNow()
	-- falling saucers move every frame (they are quick and seen from far)
	for m, f in falls do
		if not m.Parent then
			falls[m] = nil
			continue
		end
		local pose = fallPose(f, serverNow)
		for i, p in f.parts do
			table.insert(parts, p)
			table.insert(cfs, pose * f.offsets[i])
		end
	end
	if not (lite and frame % 2 == 1) then
		local range = if lite then C.AnimRange * 0.5 else C.AnimRange
		for m, s in siteList do
			if not m.Parent then
				siteList[m] = nil
				continue
			end
			if (camPos - s.center).Magnitude > range then
				continue
			end
			for _, mv in s.movers do
				if not mv.part.Parent then
					continue
				end
				if mv.kind == "Bit" then
					local cf = mv.base * CFrame.new(0, math.sin(now * 2 + mv.phase) * 0.35, 0) * CFrame.Angles(0, now * 1.6 + mv.phase, 0)
					table.insert(parts, mv.part)
					table.insert(cfs, cf)
				elseif mv.kind == "Bob" then
					local cf = mv.base * CFrame.new(0, math.sin(now * 1.3 + mv.phase) * 0.3, 0) * CFrame.Angles(math.sin(now + mv.phase) * 0.05, 0, math.sin(now * 0.8 + mv.phase) * 0.06)
					table.insert(parts, mv.part)
					table.insert(cfs, cf)
				else
					mv.part.Transparency = 0.35 + math.sin(now * 3) * 0.2
				end
			end
		end
	end
	if #parts > 0 then
		workspace:BulkMoveTo(parts, cfs, Enum.BulkMoveMode.FireCFrameChanged)
		table.clear(parts)
		table.clear(cfs)
	end
	if frame % 10 == 0 and next(pins) ~= nil then
		local me = myPosition() or camPos
		for p, pin in pins do
			if not p.Parent then
				pin.gui:Destroy()
				pins[p] = nil
				continue
			end
			local hide = (Vector3.new(me.X, 0, me.Z) - Vector3.new(p.Position.X, 0, p.Position.Z)).Magnitude < C.PinHide
			if pin.gui.Enabled == hide then
				pin.gui.Enabled = not hide
			end
		end
	end
end)
