--!strict
-- The "home" icon (your raft): a plain drawn house, orange walls and a green roof, no emoji (brother A 2026-12-10:
-- "change home logo shouldn't be emoji should be a plain icon, be orange-green"). Drawn from Frames so it needs no
-- uploaded picture. HomeIcon.Draw(parent) fills a square GuiObject (put it on a white or light badge).
local HomeIcon = {}

local ORANGE = Color3.fromRGB(255, 140, 30)
local GREEN = Color3.fromRGB(60, 180, 70)
local DOOR = Color3.fromRGB(110, 60, 25)

local function box(parent: Instance, name: string, x: number, y: number, w: number, h: number, color: Color3, z: number): Frame
	local f = Instance.new("Frame")
	f.Name = name
	f.AnchorPoint = Vector2.new(0.5, 0.5)
	f.Position = UDim2.fromScale(x, y)
	f.Size = UDim2.fromScale(w, h)
	f.BackgroundColor3 = color
	f.BorderSizePixel = 0
	f.ZIndex = z
	f.Parent = parent
	return f
end

function HomeIcon.Draw(parent: GuiObject): Frame
	local holder = Instance.new("Frame")
	holder.Name = "HomeIcon"
	holder.AnchorPoint = Vector2.new(0.5, 0.5)
	holder.Position = UDim2.fromScale(0.5, 0.5)
	holder.Size = UDim2.fromScale(0.78, 0.78)
	holder.BackgroundTransparency = 1
	holder.ZIndex = parent.ZIndex + 1
	holder.Parent = parent
	local z = holder.ZIndex
	-- Roof: a green diamond; the walls cover its lower half so a triangle shows.
	local roof = box(holder, "Roof", 0.5, 0.47, 0.6, 0.6, GREEN, z)
	roof.Rotation = 45
	local aspect = Instance.new("UIAspectRatioConstraint")
	aspect.Parent = roof
	box(holder, "Walls", 0.5, 0.7, 0.62, 0.44, ORANGE, z + 1)
	local door = box(holder, "Door", 0.5, 0.79, 0.18, 0.26, DOOR, z + 2)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0.3, 0)
	c.Parent = door
	return holder
end

return HomeIcon
