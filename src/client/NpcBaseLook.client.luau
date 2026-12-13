--!strict
-- Life round the NPC bases (NpcBaseService, Config.NPC_BASES Area): looks only, drawn on this client so nothing is
-- sent over the network. The server leaves a part tagged "NpcBaseAmbient" at a base's middle with attributes Kind
-- (Gulls | Divers | Butterflies | Fish), Count, Radius, Height. Drawn only while the camera is within RANGE studs.
--   Gulls: circle overhead (daytime). Divers: circle, then drop into the water and come up again (daytime).
--   Butterflies: flutter low over the rafts (daytime). Fish: jump out of the water in little arcs.

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local BirdRig = require(Shared:WaitForChild("BirdRig"))

local RANGE = 320
local SEA = Config.RAFT_DECK_Y

local view = Instance.new("Folder")
view.Name = "NpcBaseLife"
view.Parent = workspace

type Thing = { model: Model?, parts: { BasePart }, rig: any, phase: number, speed: number, radius: number, height: number }
type Group = { anchor: BasePart, kind: string, things: { Thing }, folder: Folder, shown: boolean }
local groups: { [BasePart]: Group } = {}

local function part(parent: Instance, size: Vector3, color: Color3, material: Enum.Material?): Part
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide = false
	p.CanTouch = false
	p.CanQuery = false
	p.CastShadow = false
	p.Size = size
	p.Color = color
	p.Material = material or Enum.Material.SmoothPlastic
	p.Parent = parent
	return p
end

local BUTTERFLY = { Color3.fromRGB(255, 170, 60), Color3.fromRGB(120, 200, 255), Color3.fromRGB(255, 120, 190), Color3.fromRGB(255, 230, 90) }
local FISH = { Color3.fromRGB(200, 215, 225), Color3.fromRGB(250, 160, 90), Color3.fromRGB(150, 200, 220) }

local function makeThing(g: Group, i: number, count: number): Thing
	local radius = (g.anchor:GetAttribute("Radius") :: number?) or 20
	local height = (g.anchor:GetAttribute("Height") :: number?) or 0
	local t: Thing = {
		model = nil,
		parts = {},
		rig = nil,
		phase = (i / count) * math.pi * 2,
		speed = (0.3 + (i % 3) * 0.08) * (if i % 2 == 0 then -1 else 1),
		radius = radius * (0.6 + (i % 4) * 0.15),
		height = height + (i % 3) * 3,
	}
	if g.kind == "Butterflies" then
		local c = BUTTERFLY[(i - 1) % #BUTTERFLY + 1]
		t.parts = { part(g.folder, Vector3.new(0.7, 0.05, 0.6), c, Enum.Material.Neon), part(g.folder, Vector3.new(0.7, 0.05, 0.6), c, Enum.Material.Neon) }
		t.speed *= 1.6
	elseif g.kind == "Fish" then
		local c = FISH[(i - 1) % #FISH + 1]
		t.parts = { part(g.folder, Vector3.new(0.5, 0.7, 1.6), c), part(g.folder, Vector3.new(0.15, 0.6, 0.6), c:Lerp(Color3.new(0, 0, 0), 0.2)) }
	else
		task.spawn(function()
			local rig = BirdRig.Build(if g.kind == "Divers" then "Cormorant" else "Gull")
			if rig then
				rig.model.Parent = g.folder
				t.rig = rig
			end
		end)
	end
	return t
end

local function addGroup(anchor: Instance)
	if not anchor:IsA("BasePart") or groups[anchor] then
		return
	end
	local kind = anchor:GetAttribute("Kind")
	if typeof(kind) ~= "string" then
		return
	end
	local f = Instance.new("Folder")
	f.Name = kind
	local g: Group = { anchor = anchor, kind = kind, things = {}, folder = f, shown = false }
	local count = math.clamp((anchor:GetAttribute("Count") :: number?) or 3, 1, 12)
	for i = 1, count do
		table.insert(g.things, makeThing(g, i, count))
	end
	groups[anchor] = g
end

local function removeGroup(anchor: Instance)
	local g = groups[anchor :: BasePart]
	if g then
		g.folder:Destroy()
		groups[anchor :: BasePart] = nil
	end
end

for _, a in CollectionService:GetTagged("NpcBaseAmbient") do
	addGroup(a)
end
CollectionService:GetInstanceAddedSignal("NpcBaseAmbient"):Connect(addGroup)
CollectionService:GetInstanceRemovedSignal("NpcBaseAmbient"):Connect(removeGroup)

local function hide(t: Thing)
	for _, p in t.parts do
		p.Transparency = 1
	end
end

RunService.RenderStepped:Connect(function()
	local cam = workspace.CurrentCamera
	if not cam then
		return
	end
	local now = os.clock()
	local night = workspace:GetAttribute("IsNight") == true
	for anchor, g in groups do
		if not anchor.Parent then
			removeGroup(anchor)
			continue
		end
		local mid = anchor.Position
		local near = (cam.CFrame.Position - mid).Magnitude < RANGE
		local show = near and not (night and g.kind ~= "Fish")
		if show ~= g.shown then
			g.shown = show
			g.folder.Parent = if show then view else nil
		end
		if not show then
			continue
		end
		for _, t in g.things do
			local a = t.phase + now * t.speed
			if g.kind == "Gulls" or g.kind == "Divers" then
				local rig = t.rig
				if rig then
					local y = SEA + t.height
					local flap = math.sin(now * 6 + t.phase) * 0.8
					if g.kind == "Divers" then
						-- every 9 s: a 2 s plunge into the water and back up
						local c = (now + t.phase * 3) % 9
						if c < 2 then
							local k = math.sin(c / 2 * math.pi)
							y = SEA + t.height - (t.height + 2) * k
							flap = -0.9 -- wings folded back in the dive
						end
					end
					local pos = mid + Vector3.new(math.cos(a) * t.radius, y - mid.Y, math.sin(a) * t.radius)
					local a2 = a + 0.1 * math.sign(t.speed)
					local ahead = mid + Vector3.new(math.cos(a2) * t.radius, y - mid.Y, math.sin(a2) * t.radius)
					rig.model:PivotTo(CFrame.lookAt(pos, ahead) * CFrame.Angles(0, 0, -0.35 * math.sign(t.speed)))
					BirdRig.Pose(rig, flap)
				end
			elseif g.kind == "Butterflies" then
				local r = t.radius * (0.7 + 0.3 * math.sin(now * 0.7 + t.phase))
				local pos = mid + Vector3.new(math.cos(a) * r, 3 + math.sin(now * 2.3 + t.phase) * 1.2 + 2, math.sin(a) * r)
				local face = CFrame.lookAt(pos, pos + Vector3.new(-math.sin(a), 0, math.cos(a)) * math.sign(t.speed))
				local w = math.sin(now * 18 + t.phase) * 0.9
				t.parts[1].CFrame = face * CFrame.Angles(0, 0, w) * CFrame.new(-0.35, 0, 0)
				t.parts[2].CFrame = face * CFrame.Angles(0, 0, -w) * CFrame.new(0.35, 0, 0)
				t.parts[1].Transparency = 0
				t.parts[2].Transparency = 0
			else -- Fish: one jump every ~5 s each, at a spot that moves round the ring
				local c = (now + t.phase * 2) % 5
				if c > 1.2 then
					hide(t)
				else
					local k = c / 1.2
					local spot = math.floor((now + t.phase * 2) / 5) + t.phase
					local base = mid + Vector3.new(math.cos(spot * 2.1) * t.radius, 0, math.sin(spot * 2.1) * t.radius)
					local dir = Vector3.new(math.cos(spot), 0, math.sin(spot))
					local pos = base + dir * (k - 0.5) * 4 + Vector3.new(0, SEA - mid.Y + math.sin(k * math.pi) * 3, 0)
					local tilt = (0.5 - k) * 2.2
					local cf = CFrame.lookAt(pos, pos + dir) * CFrame.Angles(tilt, 0, 0)
					t.parts[1].CFrame = cf
					t.parts[2].CFrame = cf * CFrame.new(0, 0, 1)
					t.parts[1].Transparency = 0
					t.parts[2].Transparency = 0
				end
			end
		end
	end
end)
