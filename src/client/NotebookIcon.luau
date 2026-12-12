--!strict
-- The "Notebook" icon (brother A 2026-12-12: the Ship's Log is now the kid's spiral notebook from the backpack): a
-- blue cover with a white label, the page edge and a spiral down the left. Drawn from Frames (no uploaded picture),
-- like HomeIcon. NotebookIcon.Draw(parent) fills a square GuiObject.
local NotebookIcon = {}

local COVER = Color3.fromRGB(70, 140, 230)
local COVER_DARK = Color3.fromRGB(30, 70, 150)
local PAGE = Color3.fromRGB(255, 252, 240)
local RING = Color3.fromRGB(70, 70, 80)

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

local function round(f: GuiObject, r: number)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(r, 0)
	c.Parent = f
end

function NotebookIcon.Draw(parent: GuiObject): Frame
	local holder = Instance.new("Frame")
	holder.Name = "NotebookIcon"
	holder.AnchorPoint = Vector2.new(0.5, 0.5)
	holder.Position = UDim2.fromScale(0.5, 0.46)
	holder.Size = UDim2.fromScale(0.8, 0.8)
	holder.BackgroundTransparency = 1
	holder.Rotation = -6
	holder.ZIndex = parent.ZIndex + 1
	holder.Parent = parent
	local aspect = Instance.new("UIAspectRatioConstraint")
	aspect.Parent = holder
	local z = holder.ZIndex
	local page = box(holder, "Pages", 0.56, 0.52, 0.72, 0.9, PAGE, z) -- the page edge peeking out on the right
	round(page, 0.12)
	local cover = box(holder, "Cover", 0.52, 0.5, 0.7, 0.9, COVER, z + 1)
	round(cover, 0.12)
	local edge = Instance.new("UIStroke")
	edge.Color = COVER_DARK
	edge.Thickness = 2
	edge.Parent = cover
	local tag = box(holder, "Label", 0.56, 0.36, 0.42, 0.2, PAGE, z + 2)
	round(tag, 0.2)
	box(tag, "Line", 0.5, 0.5, 0.7, 0.12, Color3.fromRGB(120, 150, 210), z + 3)
	for i = 0, 4 do -- the spiral
		local ring = box(holder, "Ring", 0.2, 0.16 + i * 0.17, 0.16, 0.08, RING, z + 3)
		round(ring, 0.5)
	end
	return holder
end

return NotebookIcon
