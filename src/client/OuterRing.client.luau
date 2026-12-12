--!strict
-- The outer-ring places, client side (OuterRingService). Looks only; the server decides every show.
--  * Each crew sees only its own outer ring: other crews' place Models are kept out of the world on this client
--    (their towns overlap ours a little on the big grid).
--  * One Heartbeat loop: beacons turn (part attribute Spin, rad/s), the radio mast blinks once its power is on
--    (model attribute Power, part attribute Blink), the seaplane's propeller spins while Spinning (BulkMoveTo).
--    Only places within Config.OUTER_RING.FxRange of the camera; LiteMode turns at half the rate.
--  * A sound when a show starts (ShowAt), and a splash when the lifeboat is down.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Audio = require(script.Parent:WaitForChild("Audio")) :: any
local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))

local player = Players.LocalPlayer
local folder = workspace:WaitForChild("OuterRing") :: Folder
local rafts = workspace:WaitForChild("Rafts")

local FX_RANGE: number = Config.OUTER_RING.FxRange
local SHOW_SOUND: { [string]: string } = { DriveIn = "Sparkle", RadioStation = "Bolt", CoastGuard = "Creak", Airstrip = "BoatBoost" }

local away = Instance.new("Folder") -- other crews' places, out of the world on this client
away.Name = "OuterRingAway"
away.Parent = ReplicatedStorage

type Place = {
	model: Model,
	centre: Vector3,
	spinners: { { part: BasePart, home: CFrame, rate: number } },
	blinkers: { { part: BasePart, light: PointLight? } },
	prop: { part: BasePart, home: CFrame }?,
	angle: number,
	propAngle: number,
	lit: boolean?,
}
local places: { [Model]: Place } = {}

local function myRaftName(): string?
	local leaderId = player:GetAttribute("CrewLeaderId")
	local raft = (if typeof(leaderId) == "number" then rafts:FindFirstChild(`Raft_{leaderId}`) else nil)
		or rafts:FindFirstChild(`Raft_{player.UserId}`)
	return if raft then raft.Name else nil
end

local function sort(m: Model)
	local mine = m:GetAttribute("RaftName") == myRaftName()
	if mine and m.Parent == away then
		m.Parent = folder
	elseif not mine and m.Parent == folder then
		m.Parent = away
	end
end

local function sortAll()
	for _, m in folder:GetChildren() do
		if m:IsA("Model") then
			sort(m)
		end
	end
	for m in places do -- streamed out or gone: let go of it
		if m.Parent == nil then
			places[m] = nil
		end
	end
	for _, m in away:GetChildren() do
		if m:IsA("Model") then
			if m:GetAttribute("RaftName") == nil then
				m:Destroy()
			else
				sort(m)
			end
		end
	end
end

-- A moving part of a place (beacon, mast light, propeller); only the place's own parts (not chests).
local function classify(p: Place, d: Instance)
	if not d:IsA("BasePart") or d.Parent ~= p.model then
		return
	end
	local rate = d:GetAttribute("Spin")
	if typeof(rate) == "number" then
		table.insert(p.spinners, { part = d, home = d.CFrame, rate = rate })
	end
	if d:GetAttribute("Blink") == true then
		table.insert(p.blinkers, { part = d, light = d:FindFirstChildOfClass("PointLight") })
		p.lit = nil
	end
	if d.Name == "BannerPlane_propeller" then
		p.prop = { part = d, home = d.CFrame }
	end
end

local function track(m: Model)
	if places[m] then
		return
	end
	local c = m:GetAttribute("Centre")
	local p: Place = {
		model = m,
		centre = if typeof(c) == "Vector3" then c else m:GetPivot().Position,
		spinners = {},
		blinkers = {},
		prop = nil,
		angle = 0,
		propAngle = 0,
	}
	for _, d in m:GetChildren() do
		classify(p, d)
	end
	places[m] = p
	-- Review fix: with streaming a part can arrive after the Model; pick it up then.
	m.ChildAdded:Connect(function(d)
		if places[m] == p then
			classify(p, d)
		end
	end)
	m:GetAttributeChangedSignal("ShowAt"):Connect(function()
		if m.Parent ~= folder then
			return
		end
		local name = SHOW_SOUND[tostring(m:GetAttribute("Place"))]
		if name then
			Audio.Play(name, places[m] and places[m].centre or m:GetPivot().Position)
		end
	end)
	m:GetAttributeChangedSignal("Lowered"):Connect(function()
		if m.Parent == folder and m:GetAttribute("Lowered") == true then
			task.delay(3, function()
				Audio.Play("Splash", m:GetPivot().Position)
			end)
		end
	end)
	m.Destroying:Connect(function()
		places[m] = nil
	end)
end

local function added(child: Instance)
	if child:IsA("Model") then
		task.defer(function() -- after the whole place has arrived
			if child.Parent then
				track(child)
				sort(child)
			end
		end)
	end
end
folder.ChildAdded:Connect(added)
for _, child in folder:GetChildren() do
	added(child)
end
player:GetAttributeChangedSignal("CrewLeaderId"):Connect(sortAll)
rafts.ChildAdded:Connect(function()
	task.defer(sortAll)
end)
task.spawn(function()
	while true do
		task.wait(3)
		sortAll()
	end
end)

local parts: { BasePart } = {}
local frames: { CFrame } = {}
RunService.Heartbeat:Connect(function(dt: number)
	local camera = workspace.CurrentCamera
	if not camera then
		return
	end
	local at = camera.CFrame.Position
	local lite = workspace:GetAttribute("LiteMode") == true
	local blinkOn = (os.clock() % 1.6) < 0.8
	table.clear(parts)
	table.clear(frames)
	for m, p in places do
		if m.Parent ~= folder then
			continue
		end
		if (Vector3.new(p.centre.X, at.Y, p.centre.Z) - at).Magnitude > FX_RANGE then
			continue
		end
		p.angle += dt * (if lite then 0.5 else 1)
		for _, s in p.spinners do
			if s.part.Parent == m then -- not packed away by PlaceLod
				table.insert(parts, s.part)
				table.insert(frames, s.home * CFrame.Angles(0, p.angle * s.rate, 0))
			end
		end
		if p.prop and p.prop.part.Parent == m then
			if m:GetAttribute("Spinning") == true then
				p.propAngle += dt * 28
				table.insert(parts, p.prop.part)
				table.insert(frames, p.prop.home * CFrame.Angles(0, 0, p.propAngle))
			elseif p.propAngle ~= 0 then
				p.propAngle = 0
				table.insert(parts, p.prop.part)
				table.insert(frames, p.prop.home)
			end
		end
		if #p.blinkers > 0 then
			local on = m:GetAttribute("Power") == true and blinkOn
			if on ~= p.lit then
				p.lit = on
				for _, b in p.blinkers do
					b.part.Transparency = if on then 0 else 0.55
					if b.light then
						b.light.Brightness = if on then 4 else 0.4
					end
				end
			end
		end
	end
	if #parts > 0 then
		workspace:BulkMoveTo(parts, frames, Enum.BulkMoveMode.FireCFrameChanged)
	end
end)
