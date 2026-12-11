--!strict
-- Rendered item pictures for the UI (A-AI 2026-12-09; brother A: "you still have plain UI with emoji ... look at
-- other games and see the correct method"). The hits show soft-lit 3D item pictures with a dark outline, not emoji.
-- Placeholder art from the Creator Store: the brothers may redraw.
--
-- Icons.Put(label, key) shows the picture inside a TextLabel / TextButton (an ImageLabel child named "Pic"). The emoji
-- stays as the label's text until the picture has loaded, so a picture that is still in review (or was refused)
-- never leaves an empty button. key = a name below or the emoji the code already uses.
local Icons = {}

-- Free Creator Store icons (brother A 2026-12-09: "why not use real things rather than making from scratch"). Ids are
-- IMAGE ids (a decal's Texture), all checked by eye; log in docs/assets.md. Our own Blender renders are no longer used:
-- one (a heart made of two pink spheres) was refused by Roblox moderation and put a warning on the account.
-- No picture yet (emoji stays): Scrap, Plastic.
Icons.IMAGES = {
	Controller = "rbxthumb://type=Asset&id=82270605307346&w=150&h=150", -- white gamepad (xNoraStudio "gamepad icon"): Controls
	Plank = "rbxassetid://100551514231419", -- painted log (srnatsuno "Icon Cartoon")
	Rope = "rbxassetid://135134834531835", -- coiled rope (supperburnout280)
	Fish = "rbxassetid://115778389886121", -- blue fish (HerrorS2 "Outline 256")
	Bag = "rbxassetid://88658578258778", -- travel bag (srnatsuno): the Sack (🎒 in the toolbar)
	Backpack = "rbxthumb://type=Asset&id=128065467156531&w=150&h=150", -- the Backpack button: our plain backpack (BACKPACK_LOOK), its thumbnail
	Craft = "rbxassetid://113114870583365", -- hammer + wrench + hard hat (HerrorS2)
	Book = "rbxassetid://116095676334956", -- red book (srnatsuno)
	Bottle = "rbxassetid://121588188091233", -- rolled message scroll (srnatsuno)
	Crew = "rbxassetid://14761436224", -- two people (Svogic)
	Rod = "rbxassetid://97251558021176", -- red fishing rod (jn7jj)
	-- 2026-12-09 brother A "change hook and fight logo": a bright orange hook and a gold sword.
	Hook = "rbxassetid://109128381395665", -- the throw net (Brave_WhiteTigerz "Net for fishing", decal 89733137508493); was the orange hook 135286437949434
	Fight = "rbxassetid://293066161", -- trident, yellow outline (TemplarJackal, decal 293066162); was the sword 125410429782579
	Health = "rbxassetid://13321877099", -- white heart, tinted red below (NyamusChan)
	Food = "rbxassetid://13312411553", -- white drumstick, tinted (DesignWithMarko)
	Water = "rbxassetid://13492318033", -- white drop, tinted blue (NyamusChan)
	Map = "rbxassetid://71159256446538", -- treasure map (emanuel14480)
	Compass = "rbxthumb://type=Asset&id=48786857&w=150&h=150", -- blue compass (franch112 decal "Compass-icon"): the Classes button (brother A 2026-12-10)
	Crown = "rbxassetid://125916107464931", -- gold crown (HerrorS2)
	-- 2026-12-10 Dock buttons (emoji can't take an outline): free Creator Store pictures, checked by eye.
	Medal = "rbxthumb://type=Asset&id=17679796949&w=150&h=150", -- decals: the thumbnail link loads, the bare id doesn't -- gold star medal, red ribbon (The C O O L People "gold_medal")
	Calendar = "rbxthumb://type=Asset&id=117288212045826&w=150&h=150", -- cartoon "31" calendar page (Medo Hub)
	Gear = "rbxthumb://type=Asset&id=7059346386&w=150&h=150", -- white cog, tinted below (Mwystik "Gear/Settings/Options Icon")
	Quests = "rbxassetid://121588188091233", -- the rolled scroll (same picture as Bottle)
	Axe = "rbxthumb://type=Asset&id=121124054442155&w=150&h=150",
	Headphones = "rbxthumb://type=Asset&id=103081816845736&w=150&h=150", -- white headphones (Ma1lo037 decal "Headphones Icon"): the sound tip
	Knife = "rbxthumb://type=Asset&id=76800587656626&w=150&h=150", -- our Studio AI butter knife (the starter weapon), its thumbnail -- our Studio AI axe (Config.CHOP.AxeMesh), its thumbnail
} :: { [string]: string }

-- White silhouettes get a colour.
Icons.TINT = {
	Health = Color3.fromRGB(235, 60, 70),
	Food = Color3.fromRGB(235, 150, 80),
	Water = Color3.fromRGB(70, 160, 240),
	Crew = Color3.fromRGB(110, 190, 255), -- the grey people picture, made bright
	Gear = Color3.fromRGB(120, 175, 240),
} :: { [string]: Color3 }

-- Every picture gets a thick dark outline, like the hits' buttons (brother A 2026-12-10, with screenshots: "none of the
-- UI has backgrounds, they are outlined and saturated"): 8 dark copies of the picture nudged round it, under it.
local INK = Color3.fromRGB(24, 22, 28)
local DIRS = { { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 }, { 0.71, 0.71 }, { -0.71, 0.71 }, { 0.71, -0.71 }, { -0.71, -0.71 } }
local NO_INK = { [Icons.IMAGES.Fight] = true } -- thin pictures that already have their own outline
local function outline(label: GuiObject, pic: ImageLabel)
	local px = if NO_INK[pic.Image] then 0 else 3
	for i, d in DIRS do
		local name = "Ink" .. i
		local c = label:FindFirstChild(name) :: ImageLabel?
		if not c then
			local made = Instance.new("ImageLabel")
			made.Name = name
			made.BackgroundTransparency = 1
			made.AnchorPoint = pic.AnchorPoint
			made.ScaleType = Enum.ScaleType.Fit
			made.ImageColor3 = INK
			made.Parent = label
			c = made
		end
		local copy = c :: ImageLabel
		copy.Position = pic.Position + UDim2.fromOffset(d[1] * px, d[2] * px)
		copy.Size = pic.Size
		copy.Image = pic.Image
		copy.Visible = pic.Visible and px > 0
		copy.ZIndex = label.ZIndex
	end
	pic.ZIndex = label.ZIndex + 1
end

-- The emoji the game used before: each one maps to its picture.
local BY_EMOJI: { [string]: string } = {
	["❤️"] = "Health",
	["🍗"] = "Food",
	["💧"] = "Water",
	["⚓"] = "Hook",
	["🎣"] = "Rod",
	["🛶"] = "Fight",
	["🔱"] = "Fight",
	["🌲"] = "Plank",
	["🪓"] = "Axe",
	["🍴"] = "Knife",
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
	["🎮"] = "Controller",
	["🏅"] = "Medal",
	["🎄"] = "Calendar",
	["📜"] = "Quests",
	["🎧"] = "Headphones",
}

function Icons.Image(key: string): string?
	return Icons.IMAGES[BY_EMOJI[key] or key]
end

-- inset: px of space kept round the picture (default 2).
function Icons.Put(label: GuiObject, key: string, inset: number?)
	local image = Icons.Image(key)
	local pic = label:FindFirstChild("Pic") :: ImageLabel?
	local emoji = if Icons.IMAGES[key] then "" else key -- an emoji stays as its own fallback; a picture name shows nothing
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
			outline(label, pic)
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
	p.ImageColor3 = Icons.TINT[BY_EMOJI[key] or key] or Color3.new(1, 1, 1)
	p.Visible = true
	outline(label, p)
	if p.IsLoaded then
		(label :: any).Text = ""
	end
end

return Icons
