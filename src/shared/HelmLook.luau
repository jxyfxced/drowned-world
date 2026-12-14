--!strict
-- HelmLook: the one look of each boat's controls (boss 2026-12-14: "handle isn't even the same handle"). The boat
-- (BoatService, seen from outside) and the first-person view (FirstPersonArms) build the SAME handlebar / wheel /
-- tiller from here, so the bar you hold in first person is the boat's own bar: chrome bar, black rubber grips with
-- flanges and end caps, a clamp, a small gauge in the boat's colours (Config.FP_VIEW.HelmLook).
-- Helm frame: X right, Y up, -Z forward (away from the driver); the pivot is the bar centre / wheel hub / tiller grip.
-- Sizes are first-person studs; the boat's copy is scaled up (Config.BOAT_HELM.Scale).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))

local HelmLook = {}

export type Piece = { part: BasePart, off: CFrame }
export type Grip = { cf: CFrame, radius: number } -- grip axis = the frame's X; the fist wraps round it

local rad = math.rad
local CHROME = Color3.fromRGB(205, 210, 220)
local RUBBER = Color3.fromRGB(28, 28, 30)

local function colors(boat: string?): { [string]: Color3 }
	local all = (Config.FP_VIEW :: any).HelmLook or {}
	return (boat and all[boat]) or all.Default or { Body = Color3.fromRGB(255, 205, 40), Trim = Color3.fromRGB(30, 120, 220) }
end

local function bit(list: { Piece }, name: string, size: Vector3, off: CFrame, color: Color3, mat: Enum.Material, shape: Enum.PartType?)
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.Color = color
	p.Material = mat
	if shape then
		p.Shape = shape
	end
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Massless = true
	table.insert(list, { part = p, off = off })
end

local CYL = Enum.PartType.Cylinder -- a cylinder runs along its X
local ALONG_Z = CFrame.Angles(0, rad(90), 0)
local ALONG_Y = CFrame.Angles(0, 0, rad(90))

-- Where the hands hold this kind, in the helm frame (right, left; nil = that hand rests).
function HelmLook.Grips(kind: string): (Grip?, Grip?)
	if kind == "Bars" then
		return { cf = CFrame.new(0.84, 0, 0), radius = 0.07 }, { cf = CFrame.new(-0.84, 0, 0), radius = 0.07 }
	elseif kind == "Wheel" then
		local R = 0.55
		return { cf = CFrame.Angles(0, 0, rad(-62)) * CFrame.new(0, R, 0), radius = 0.045 },
			{ cf = CFrame.Angles(0, 0, rad(62)) * CFrame.new(0, R, 0), radius = 0.045 }
	end
	return { cf = ALONG_Z, radius = 0.085 }, nil -- Tiller: the right fist on the grip
end

-- The parts of this kind of controls and where each sits in the helm frame (new parts, not parented).
function HelmLook.Pieces(kind: string, boat: string?): { Piece }
	local c = colors(boat)
	local list: { Piece } = {}
	if kind == "Bars" then
		bit(list, "Bar", Vector3.new(1.36, 0.075, 0.075), CFrame.new(0, 0, 0), CHROME, Enum.Material.Metal, CYL)
		for _, s in { 1, -1 } do
			bit(list, "Grip", Vector3.new(0.36, 0.14, 0.14), CFrame.new(0.84 * s, 0, 0), RUBBER, Enum.Material.Rubber, CYL)
			bit(list, "Flange", Vector3.new(0.035, 0.2, 0.2), CFrame.new(0.645 * s, 0, 0), RUBBER, Enum.Material.Rubber, CYL)
			bit(list, "EndCap", Vector3.new(0.05, 0.12, 0.12), CFrame.new(1.04 * s, 0, 0), CHROME, Enum.Material.Metal, CYL)
			-- the lever under each grip (throttle right, brake left) and the switch pod beside it
			bit(list, "Lever", Vector3.new(0.32, 0.03, 0.05), CFrame.new(0.82 * s, -0.035, -0.11) * CFrame.Angles(0, rad(-6 * s), 0), CHROME, Enum.Material.Metal)
			bit(list, "Pod", Vector3.new(0.09, 0.11, 0.12), CFrame.new(0.6 * s, 0, 0), c.Trim, Enum.Material.SmoothPlastic)
		end
		bit(list, "Clamp", Vector3.new(0.3, 0.13, 0.15), CFrame.new(0, 0, 0), Color3.fromRGB(60, 64, 72), Enum.Material.Metal)
		bit(list, "Cowl", Vector3.new(0.5, 0.12, 0.34), CFrame.new(0, -0.07, -0.04), c.Body, Enum.Material.SmoothPlastic)
		-- the little gauge on the clamp, tipped up to face you
		local g = CFrame.new(0, 0.11, 0.02) * CFrame.Angles(rad(-15), 0, 0)
		bit(list, "Gauge", Vector3.new(0.06, 0.22, 0.22), g * ALONG_Z, c.Trim, Enum.Material.SmoothPlastic, CYL)
		bit(list, "GaugeFace", Vector3.new(0.01, 0.17, 0.17), g * CFrame.new(0, 0, 0.031) * ALONG_Z, Color3.fromRGB(250, 250, 245), Enum.Material.SmoothPlastic, CYL)
		bit(list, "Needle", Vector3.new(0.012, 0.075, 0.008), g * CFrame.new(0.015, 0.02, 0.038) * CFrame.Angles(0, 0, rad(-40)), Color3.fromRGB(230, 50, 40), Enum.Material.SmoothPlastic)
		bit(list, "Stem", Vector3.new(0.9, 0.13, 0.13), CFrame.new(0, -0.5, 0.04) * ALONG_Y, c.Body, Enum.Material.SmoothPlastic, CYL)
	elseif kind == "Wheel" then
		local R, n = 0.55, 16
		for i = 1, n do
			local a = (i - 0.5) * 2 * math.pi / n
			bit(list, "Rim", Vector3.new(2 * math.pi * R / n * 1.08, 0.09, 0.09), CFrame.Angles(0, 0, a) * CFrame.new(0, R, 0), RUBBER, Enum.Material.Rubber, CYL)
		end
		for i = 1, 3 do
			local a = (i - 1) * 2 * math.pi / 3 + math.pi
			bit(list, "Spoke", Vector3.new(0.06, R, 0.04), CFrame.Angles(0, 0, a) * CFrame.new(0, R / 2, 0), CHROME, Enum.Material.Metal)
		end
		bit(list, "Hub", Vector3.new(0.1, 0.22, 0.22), ALONG_Z, c.Trim, Enum.Material.SmoothPlastic, CYL)
		bit(list, "HubCap", Vector3.new(0.02, 0.13, 0.13), CFrame.new(0, 0, 0.055) * ALONG_Z, c.Body, Enum.Material.SmoothPlastic, CYL)
		bit(list, "Column", Vector3.new(0.12, 0.12, 1.0), CFrame.new(0, 0, -0.55), Color3.fromRGB(60, 64, 72), Enum.Material.Metal)
	else -- Tiller: the outboard's arm, a twist-grip on its end, a red cap
		bit(list, "Arm", Vector3.new(0.13, 0.11, 1.4), CFrame.new(0, 0, 0.85), Color3.fromRGB(55, 58, 66), Enum.Material.SmoothPlastic)
		bit(list, "Grip", Vector3.new(0.4, 0.17, 0.17), ALONG_Z, RUBBER, Enum.Material.Rubber, CYL)
		bit(list, "Flange", Vector3.new(0.035, 0.22, 0.22), CFrame.new(0, 0, 0.22) * ALONG_Z, RUBBER, Enum.Material.Rubber, CYL)
		bit(list, "EndCap", Vector3.new(0.06, 0.15, 0.15), CFrame.new(0, 0, -0.22) * ALONG_Z, c.Body, Enum.Material.SmoothPlastic, CYL)
	end
	return list
end

-- The same controls as one model (the boat's own), scaled, pivoted at the helm frame's origin.
function HelmLook.Model(kind: string, boat: string?, scale: number): Model
	local m = Instance.new("Model")
	m.Name = "Helm"
	m:SetAttribute("Helm", kind)
	for _, pc in HelmLook.Pieces(kind, boat) do
		local p = pc.part
		p.Size *= scale
		p.CFrame = pc.off.Rotation + pc.off.Position * scale
		p.Parent = m
	end
	m.WorldPivot = CFrame.identity
	return m
end

return HelmLook
