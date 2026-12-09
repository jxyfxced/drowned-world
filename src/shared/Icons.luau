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
	Plank = "rbxassetid://100551514231419", -- painted log (srnatsuno "Icon Cartoon")
	Rope = "rbxassetid://135134834531835", -- coiled rope (supperburnout280)
	Fish = "rbxassetid://115778389886121", -- blue fish (HerrorS2 "Outline 256")
	Bag = "rbxassetid://88658578258778", -- travel backpack (srnatsuno)
	Craft = "rbxassetid://113114870583365", -- hammer + wrench + hard hat (HerrorS2)
	Book = "rbxassetid://116095676334956", -- red book (srnatsuno)
	Bottle = "rbxassetid://121588188091233", -- rolled message scroll (srnatsuno)
	Crew = "rbxassetid://14761436224", -- two people (Svogic)
	Rod = "rbxassetid://97251558021176", -- red fishing rod (jn7jj)
	-- 2026-12-09 brother A "change hook and fight logo": a bright orange hook and a gold sword.
	Hook = "rbxassetid://135286437949434", -- orange fish hook (xcrslayer17 "fishing", decal 114099995602759)
	Fight = "rbxassetid://293066161", -- trident, yellow outline (TemplarJackal, decal 293066162); was the sword 125410429782579
	Health = "rbxassetid://13321877099", -- white heart, tinted red below (NyamusChan)
	Food = "rbxassetid://13312411553", -- white drumstick, tinted (DesignWithMarko)
	Water = "rbxassetid://13492318033", -- white drop, tinted blue (NyamusChan)
	Map = "rbxassetid://71159256446538", -- treasure map (emanuel14480)
	Crown = "rbxassetid://125916107464931", -- gold crown (HerrorS2)
} :: { [string]: string }

-- White silhouettes get a colour.
Icons.TINT = {
	Health = Color3.fromRGB(235, 60, 70),
	Food = Color3.fromRGB(235, 150, 80),
	Water = Color3.fromRGB(70, 160, 240),
} :: { [string]: Color3 }

-- The emoji the game used before: each one maps to its picture.
local BY_EMOJI: { [string]: string } = {
	["❤️"] = "Health",
	["🍗"] = "Food",
	["💧"] = "Water",
	["⚓"] = "Hook",
	["🎣"] = "Rod",
	["🛶"] = "Fight",
	["🔱"] = "Fight",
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
	p.ImageColor3 = Icons.TINT[BY_EMOJI[key] or key] or Color3.new(1, 1, 1)
	p.Visible = true
	if p.IsLoaded then
		(label :: any).Text = ""
	end
end

return Icons
