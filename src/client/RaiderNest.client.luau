--!strict
-- Raider nests on screen (A-AI 2026-12-11; server: RaiderNestService, tunables Config.RAIDER_NEST). Display only.
--   * Boats, buoys and ropes bob, flags wave (one RenderStepped loop, only within AnimRange of the camera; LiteMode:
--     half the range, every other frame, half the smoke). A nest whose "SinkAt" is set tips over and sinks.
--   * Your crew's nest: a floating 🏴‍☠️ pin over its flag (hidden up close); a 🔒 over the chest while guards are
--     left; when the last guard falls a sparkle, the chest glows and a "go here" cue points at it.
--   * Remotes.RaiderNest "Warn" (the evening before a raider night): a far ship horn, a boat cue at the screen edge,
--     raider lights flickering on the horizon and a short camera look out there (tap/any key ends it).
--   * "Loot": the things you got pop out of the chest. "Sink": a big splash sound.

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

local C = Config.RAIDER_NEST
if not C.Enabled then
	return
end

local player = Players.LocalPlayer
local remote = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("RaiderNest") :: RemoteEvent

local RED = Color3.fromRGB(230, 50, 45)
local GOLD = Color3.fromRGB(255, 205, 60)

local function myRaftName(): string
	local leaderId = player:GetAttribute("CrewLeaderId")
	return `Raft_{if typeof(leaderId) == "number" then leaderId else player.UserId}`
end

local function myPosition(): Vector3?
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	return if root and root:IsA("BasePart") then root.Position else nil
end

-- Badges ----------------------------------------------------------------------------------------------------------

local function badge(adornee: BasePart, icon: string, color: Color3, px: number, offset: Vector3): (BillboardGui, Frame)
	local g = Instance.new("BillboardGui")
	g.Name = "NestBadge"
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
	t.Name = "Icon"
	t.BackgroundTransparency = 1
	t.AnchorPoint = Vector2.new(0.5, 0.5)
	t.Position = UDim2.fromScale(0.5, 0.5)
	t.Size = UDim2.fromScale(0.75, 0.75)
	t.TextScaled = true
	t.Font = Enum.Font.GothamBold
	t.Text = icon
	t.Parent = f
	g.Parent = player:WaitForChild("PlayerGui")
	return g, f
end

-- Nests ------------------------------------------------------------------------------------------------------------

type Moving = { part: BasePart, base: CFrame, bob: number?, amp: number, wave: number?, pivot: Vector3? }
type Tracked = {
	model: Model,
	center: Vector3,
	moving: { Moving },
	all: { [BasePart]: CFrame }, -- every part's first pose (for the sinking)
	pin: BillboardGui?,
	pinFrame: Frame?,
	lock: BillboardGui?,
	chest: BasePart?,
	guards: number,
	conns: { RBXScriptConnection },
}
local tracked: { [Model]: Tracked } = {}

local function refresh(t: Tracked)
	local mine = t.model:GetAttribute("RaftName") == myRaftName()
	local opened = t.model:GetAttribute("Opened") == true
	local guards = t.model:GetAttribute("Guards")
	local left = if typeof(guards) == "number" then guards else 0
	-- the floating pin over the flag
	local marker = t.model:FindFirstChild("Marker")
	if mine and not opened and marker and marker:IsA("BasePart") and not t.pin then
		t.pin, t.pinFrame = badge(marker, "🏴‍☠️", RED, 46, Vector3.zero)
	end
	if t.pin and t.pinFrame then
		local icon = t.pinFrame:FindFirstChild("Icon") :: TextLabel?
		if icon then
			icon.Text = if left > 0 then "🏴‍☠️" else "🎁"
		end
		t.pinFrame.BackgroundColor3 = if left > 0 then RED else GOLD
		if opened then
			t.pin:Destroy()
			t.pin, t.pinFrame = nil, nil
		end
	end
	-- the lock over the chest while guards are left
	local chest = t.chest
	if chest and mine and left > 0 and not opened and not t.lock then
		local g = badge(chest, "🔒", Color3.fromRGB(70, 70, 80), 34, Vector3.new(0, 4.5, 0))
		g.AlwaysOnTop = false
		g.MaxDistance = 90
		t.lock = g
	end
	if t.lock and (left <= 0 or opened) then
		t.lock:Destroy()
		t.lock = nil
	end
	-- the last guard fell: sparkle, glow, and a cue to the chest
	if mine and chest and left <= 0 and t.guards > 0 and not opened then
		local me = myPosition()
		if me and (me - chest.Position).Magnitude < 160 then
			Audio.Play("Sparkle", chest.Position)
		end
		local hl = Instance.new("Highlight")
		hl.Name = "ChestGlow"
		hl.FillColor = GOLD
		hl.FillTransparency = 0.55
		hl.OutlineColor = Color3.fromRGB(255, 240, 160)
		hl.Adornee = chest.Parent
		hl.Parent = chest.Parent
	end
	if mine and chest and left <= 0 and not opened and t.model:GetAttribute("Held") ~= true then
		local at = chest.Position
		local me = myPosition()
		if me and (me - at).Magnitude < 160 then
			EdgeWarn.Show("NestChest", { guide = true, icon = "🎁", color = GOLD, at = function()
				return at
			end, near = 7 })
		end
	else
		EdgeWarn.Hide("NestChest")
	end
	if opened then
		local holder = chest and chest.Parent
		local glow = holder and holder:FindFirstChild("ChestGlow")
		if glow then
			glow:Destroy()
		end
		EdgeWarn.Hide("NestChest")
		if holder then
			task.delay(0.5, function() -- the lid flew open: sink it open
				for _, d in holder:GetDescendants() do
					if d:IsA("BasePart") and t.all[d] then
						t.all[d] = d.CFrame
					end
				end
			end)
		end
	end
	t.guards = left
end

-- Another crew's chest: its Open prompt never shows for you (only the owning crew can open it; the server checks).
local function watchPrompt(t: Tracked, prompt: ProximityPrompt)
	local function check()
		if prompt.Enabled and t.model:GetAttribute("RaftName") ~= myRaftName() then
			prompt.Enabled = false -- local only; the server's next change shows it again, and this hides it again
		end
	end
	table.insert(t.conns, prompt:GetPropertyChangedSignal("Enabled"):Connect(check))
	check()
end

local function addPart(t: Tracked, d: Instance)
	if d:IsA("ProximityPrompt") then
		watchPrompt(t, d)
		return
	end
	if not d:IsA("BasePart") or t.all[d] then
		return
	end
	t.all[d] = d.CFrame
	local bob = d:GetAttribute("Bob")
	local wave = d:GetAttribute("Wave")
	local pivot = d:GetAttribute("Pivot")
	if typeof(bob) == "number" then
		local amp = d:GetAttribute("BobAmp")
		table.insert(t.moving, { part = d, base = d.CFrame, bob = bob, amp = if typeof(amp) == "number" then amp else 1 })
	elseif typeof(wave) == "number" and typeof(pivot) == "Vector3" then
		table.insert(t.moving, { part = d, base = d.CFrame, wave = wave, pivot = pivot, amp = 1 })
	end
	if d.Name == "Base" and d.Parent and d.Parent.Name == "Chest" then
		t.chest = d
		task.defer(refresh, t)
	elseif d.Name == "Marker" then
		task.defer(refresh, t)
	end
	local smoke = d:FindFirstChild("Smoke")
	if smoke and smoke:IsA("ParticleEmitter") and workspace:GetAttribute("LiteMode") == true then
		smoke.Rate *= 0.5
	end
end

local function track(model: Instance)
	if not model:IsA("Model") or tracked[model] then
		return
	end
	local x, z = model:GetAttribute("OriginX"), model:GetAttribute("OriginZ")
	local t: Tracked = {
		model = model,
		center = Vector3.new(if typeof(x) == "number" then x else 0, Config.RAFT_DECK_Y, if typeof(z) == "number" then z else 0),
		moving = {},
		all = {},
		pin = nil,
		pinFrame = nil,
		lock = nil,
		chest = nil,
		guards = 0,
		conns = {},
	}
	tracked[model] = t
	for _, d in model:GetDescendants() do
		addPart(t, d)
	end
	local g = model:GetAttribute("Guards")
	t.guards = if typeof(g) == "number" then g else 0
	table.insert(t.conns, model.DescendantAdded:Connect(function(d)
		addPart(t, d)
	end))
	for _, name in { "Guards", "Opened", "Held" } do
		table.insert(t.conns, model:GetAttributeChangedSignal(name):Connect(function()
			refresh(t)
		end))
	end
	refresh(t)
end

local function untrack(model: Instance)
	local t = if model:IsA("Model") then tracked[model] else nil
	if not t then
		return
	end
	tracked[model :: Model] = nil
	for _, c in t.conns do
		c:Disconnect()
	end
	if t.pin then
		t.pin:Destroy()
	end
	if t.lock then
		t.lock:Destroy()
	end
	if t.chest and t.model:GetAttribute("RaftName") == myRaftName() then
		EdgeWarn.Hide("NestChest")
	end
end

for _, m in CollectionService:GetTagged("RaiderNest") do
	track(m)
end
CollectionService:GetInstanceAddedSignal("RaiderNest"):Connect(track)
CollectionService:GetInstanceRemovedSignal("RaiderNest"):Connect(untrack)
player:GetAttributeChangedSignal("CrewLeaderId"):Connect(function()
	for _, t in tracked do
		refresh(t)
	end
end)

-- The evening warning -----------------------------------------------------------------------------------------------

type Light = { dot: Frame, phase: number }
local lights: { Light } = {}
local lightHolder: Part? = nil

local function clearLights()
	if lightHolder then
		lightHolder:Destroy()
		lightHolder = nil
	end
	table.clear(lights)
end

-- A few red and orange lights low on the horizon: lanterns on raider boats far away.
local function showLights(point: Vector3)
	clearLights()
	local holder = Instance.new("Part")
	holder.Name = "RaiderLights"
	holder.Anchored = true
	holder.CanCollide, holder.CanQuery, holder.CanTouch = false, false, false
	holder.Transparency = 1
	holder.Size = Vector3.new(1, 1, 1)
	holder.Position = point + Vector3.new(0, 2, 0)
	holder.Parent = workspace.CurrentCamera
	lightHolder = holder
	for i = 1, 5 do
		local g = Instance.new("BillboardGui")
		g.Adornee = holder
		g.Size = UDim2.fromOffset(12, 12)
		g.LightInfluence = 0
		g.MaxDistance = 3000
		g.StudsOffsetWorldSpace = Vector3.new((i - 3) * 9 + math.random(-2, 2), math.random(0, 3), math.random(-4, 4))
		local f = Instance.new("Frame")
		f.Size = UDim2.fromScale(1, 1)
		f.BackgroundColor3 = if i % 2 == 0 then Color3.fromRGB(255, 150, 50) else RED
		f.Parent = g
		local corner = Instance.new("UICorner")
		corner.CornerRadius = UDim.new(1, 0)
		corner.Parent = f
		g.Parent = holder
		table.insert(lights, { dot = f, phase = math.random() * 6.28 })
	end
	task.delay(C.WarnBefore + 25, function()
		if lightHolder == holder then
			clearLights()
		end
	end)
end

-- A quick look out to sea at the lights, then back (any key or tap ends it early).
local glancing = false
local function glance(point: Vector3)
	if C.Glance <= 0 or glancing or player:GetAttribute("InCutscene") ~= nil then
		return
	end
	local cam = workspace.CurrentCamera
	if not cam or cam.CameraType ~= Enum.CameraType.Custom then
		return
	end
	glancing = true
	local start = cam.CFrame
	local from = start.Position
	local look = CFrame.lookAt(from, point + Vector3.new(0, 6, 0))
	local done = false
	local conn = UserInputService.InputBegan:Connect(function(input)
		if input.UserInputType ~= Enum.UserInputType.MouseMovement then
			done = true
		end
	end)
	cam.CameraType = Enum.CameraType.Scriptable
	TweenService:Create(cam, TweenInfo.new(0.7, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut), { CFrame = look }):Play()
	local stop = os.clock() + math.max(1, C.Glance - 0.7)
	while not done and os.clock() < stop and player:GetAttribute("InCutscene") == nil do
		task.wait(0.05)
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

remote.OnClientEvent:Connect(function(kind: any, a: any, b: any)
	if kind == "Warn" and typeof(a) == "Vector3" then
		if player:GetAttribute("InLobby") == true then
			return
		end
		EdgeWarn.Show("RaidWarn", {
			icon = "🚤",
			color = RED,
			at = function()
				return a
			end,
			sound = "ShipHorn",
			pitch = 0.75, -- deeper = further away
			pulse = RED,
			seconds = 9,
		})
		showLights(a)
		task.spawn(glance, a)
	elseif kind == "Loot" and typeof(a) == "table" and typeof(b) == "Vector3" then
		Audio.Play("Chest", b)
		for i, l in a do
			if typeof(l) == "table" and typeof(l.item) == "string" and typeof(l.amount) == "number" then
				task.delay(i * 0.12, function()
					ItemPop.Show(l.item, b + Vector3.new(math.random(-15, 15) / 10, 0, math.random(-15, 15) / 10), l.amount)
				end)
			end
		end
	elseif kind == "Sink" and typeof(a) == "Vector3" then
		local me = myPosition()
		if me and (me - a).Magnitude < 400 then
			Audio.Play("Splash", a, 0.6)
			task.delay(0.5, function()
				Audio.Play("Splash", a, 0.45)
			end)
		end
	end
end)

-- The one loop: bobbing, waving, sinking, the flickering lights, hiding the pin up close ----------------------------

local frame = 0
local parts: { BasePart } = {} -- reused every frame (no per-frame tables)
local cfs: { CFrame } = {}
local posed: { [BasePart]: boolean } = {}
RunService.RenderStepped:Connect(function()
	frame += 1
	local lite = workspace:GetAttribute("LiteMode") == true
	if lite and frame % 2 == 1 then
		return
	end
	local cam = workspace.CurrentCamera
	if not cam then
		return
	end
	local camPos = cam.CFrame.Position
	local now = os.clock()
	local range = if lite then C.AnimRange * 0.5 else C.AnimRange
	if #lights > 0 then
		for _, l in lights do
			local v = math.sin(now * 7 + l.phase) + math.sin(now * 13.3 + l.phase * 2)
			l.dot.BackgroundTransparency = if v > 0.4 then 0 elseif v > -0.6 then 0.45 else 0.85
		end
	end
	if next(tracked) == nil then
		return
	end
	local me = myPosition() or camPos
	table.clear(parts)
	table.clear(cfs)
	for _, t in tracked do
		if t.pin then
			local hide = (Vector3.new(me.X, 0, me.Z) - Vector3.new(t.center.X, 0, t.center.Z)).Magnitude < C.PinHide
			if t.pin.Enabled == hide then
				t.pin.Enabled = not hide
			end
		end
		local sinkAt = t.model:GetAttribute("SinkAt")
		local sinking = typeof(sinkAt) == "number"
		if not sinking and (camPos - t.center).Magnitude > range then
			continue
		end
		local sink = CFrame.identity
		if sinking then
			local k = math.clamp((workspace:GetServerTimeNow() - (sinkAt :: number)) / C.SinkSeconds, 0, 1)
			local e = k * k
			local c = t.center
			sink = CFrame.new(c - Vector3.new(0, e * C.SinkDepth, 0)) * CFrame.Angles(e * 0.35, 0, e * 0.2) * CFrame.new(-c)
		end
		if sinking then
			table.clear(posed)
		end
		for _, m in t.moving do
			local cf = m.base
			if m.bob then
				local ph = m.bob :: number
				local amp = m.amp
				cf = cf
					* CFrame.new(0, math.sin(now * 1.4 + ph) * 0.35 * amp, 0)
					* CFrame.Angles(math.sin(now * 1.1 + ph) * 0.045 * amp, 0, math.sin(now * 0.9 + ph * 1.7) * 0.07 * amp)
			elseif m.wave and m.pivot then
				local k = m.wave :: number
				local p = m.pivot :: Vector3
				local a = (math.sin(now * 3.2 - k * 2.6) * 0.28 + math.sin(now * 5.1 - k * 4) * 0.06) * k
				cf = CFrame.new(p) * CFrame.Angles(0, a, 0) * CFrame.new(-p) * cf
			end
			table.insert(parts, m.part)
			table.insert(cfs, sink * cf)
			if sinking then
				posed[m.part] = true
			end
		end
		if sinking then
			for p, base in t.all do
				if not posed[p] and p.Parent then
					table.insert(parts, p)
					table.insert(cfs, sink * base)
				end
			end
		end
	end
	if #parts > 0 then
		workspace:BulkMoveTo(parts, cfs, Enum.BulkMoveMode.FireCFrameChanged)
		table.clear(parts) -- let destroyed nests' parts go
		table.clear(cfs)
	end
end)
