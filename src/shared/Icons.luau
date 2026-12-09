--!strict
-- Rendered item pictures for the UI (A-AI 2026-12-09; brother A: "you still have plain UI with emoji ... look at
-- other games and see the correct method"). The hits show soft-lit 3D item pictures with a dark outline, not emoji.
-- tools/icons/render_icons.py draws every one in Blender with the same camera, light and outline; they were uploaded
-- to Roblox and the ids are below (log: docs/assets.md "Rendered icons"). Placeholder art: the brothers may redraw.
--
-- Icons.Put(label, key) shows the picture inside a TextLabel / TextButton (an ImageLabel child named "Pic"). The emoji
-- stays as the label's text until the picture has loaded, so a picture that is still in review (or was refused)
-- never leaves an empty button. key = a name below or the emoji the code already uses.
local Icons = {}

Icons.IMAGES = {
	Plank = "rbxassetid://115853522708470",
	Rope = "rbxassetid://135417351269142",
	Scrap = "rbxassetid://129424007859067",
	Plastic = "rbxassetid://113634873880638",
	Fish = "rbxassetid://133499165014605",
	Bag = "rbxassetid://98170229952209",
	Craft = "rbxassetid://80987568615381",
	Book = "rbxassetid://96300358920176",
	Bottle = "rbxassetid://91638964468908",
	Crew = "rbxassetid://115923531918293",
	Anchor = "rbxassetid://109061647806838",
	Rod = "rbxassetid://73924135393222",
	Fight = "rbxassetid://101498229170417",
	-- Health: the first heart render (id 76079321981073) was taken down by Roblox moderation as "sexual content" and
	-- put a warning on the account (2026-12-09). Never re-upload it; the heart stays an emoji until a brother draws one.
	Food = "rbxassetid://140388796877038",
	Water = "rbxassetid://131377440456664",
	Map = "rbxassetid://80027478281655",
	Crown = "rbxassetid://124421760519412",
	Hook = "rbxassetid://136362597311999",
} :: { [string]: string }

-- The emoji the game used before: each one maps to its picture.
local BY_EMOJI: { [string]: string } = {
	["❤️"] = "Health",
	["🍗"] = "Food",
	["💧"] = "Water",
	["⚓"] = "Hook",
	["🎣"] = "Rod",
	["🛶"] = "Fight",
	["🪓"] = "Plank",
	["🧴"] = "Plastic",
	["⚙️"] = "Scrap",
	["🧶"] = "Rope",
	["🐟"] = "Fish",
	["🐠"] = "Fish",
	["🎒"] = "Bag",
	["🔧"] = "Craft",
	["🔨"] = "Craft",
	["📖"] = "Book",
	["✉️"] = "Bottle",
	["👥"] = "Crew",
	["🗺️"] = "Map",
	["👑"] = "Crown",
}

function Icons.Image(key: string): string?
	return Icons.IMAGES[BY_EMOJI[key] or key]
end

-- inset: px of space kept round the picture (default 2).
function Icons.Put(label: GuiObject, key: string, inset: number?)
	local image = Icons.Image(key)
	local pic = label:FindFirstChild("Pic") :: ImageLabel?
	local emoji = key
	for e, name in BY_EMOJI do -- a name key ("Fight") falls back to its emoji
		if name == key and Icons.IMAGES[name] then
			emoji = e
			break
		end
	end
	(label :: any).Text = emoji
	if not image then
		if pic then
			pic.Visible = false
		end
		return
	end
	if not pic then
		local made = Instance.new("ImageLabel")
		made.Name = "Pic"
		made.BackgroundTransparency = 1
		made.AnchorPoint = Vector2.new(0.5, 0.5)
		made.Position = UDim2.fromScale(0.5, 0.5)
		local pad = inset or 2
		made.Size = UDim2.new(1, -2 * pad, 1, -2 * pad)
		made.ScaleType = Enum.ScaleType.Fit
		made.ZIndex = label.ZIndex
		made.Parent = label
		made:GetPropertyChangedSignal("IsLoaded"):Connect(function()
			if made.IsLoaded and made.Visible then
				(label :: any).Text = ""
			end
		end)
		pic = made
	end
	local p = pic :: ImageLabel
	p.Image = image
	p.Visible = true
	if p.IsLoaded then
		(label :: any).Text = ""
	end
end

return Icons
