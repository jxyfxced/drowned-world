--!strict
-- The game's UI pictures (A-AI 2026-12-09; redone 2026-12-13 on a/game-icons, boss: "game kinda have too many android
-- emojis in game after lobby"). One style everywhere: our own sticker icons (bright fill, chunky dark outline baked
-- in) packed in two sprite sheets (Config.ICON_SHEETS / ICON_CELLS), so a phone loads 2 pictures for every icon.
--
-- Icons.Put(label, key, inset?) : the picture inside a TextLabel / TextButton (an ImageLabel child named "Pic"). The
--   emoji stays as the label's text until the sheet has loaded, so a sheet still in review never leaves an empty
--   button. key = an icon name ("Fish"), an old name ("Craft") or the emoji the code already uses ("🐟").
-- Icons.Set(imageLabel, key) -> boolean : points an ImageLabel / ImageButton at the icon (false: no icon for it).
-- Icons.Name(key) -> string? : the icon name for a key/emoji. Icons.Image(key) -> string? : its picture (sheet or
--   old single picture), nil when there is none.
-- Icons.IsEmoji(codepoint) / Icons.Strip(text) : emoji helpers (IconSwap.client.luau uses them).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))

local Icons = {}

local SHEETS = Config.ICON_SHEETS
local CELLS = Config.ICON_CELLS
local CELL = Config.ICON_CELL

-- Accurate item/station name -> sheet icon aliases (Global Icon Audit).
local ALIAS: { [string]: string } = {
	Craft = "Hammer", Bottle = "Letter", Backpack = "Bag", BigSack = "Bag", Sack = "Bag",
	Hook = "Net", Net = "Net", Crowbar = "Wrench", Fight = "Trident", Controller = "Gamepad",
	Gear = "Scrap", Quests = "Scroll", Plastic = "Plastic", Scrap = "Scrap",
	MarinaHelm = "Sailboat", ScrapCompactor = "Scrap", BlueprintBoard = "Scroll",
	GalleyTripod = "Stew", CargoContainer = "Crate", CrewBunk = "House",
	VehicleSlipway = "Tower", RadarTower = "Radar", MarinaGenerator = "Bolt",
	BoathouseCabin = "House", ArmoryBench = "Hammer", HarpoonTurret = "Trident",
	PlasmaTurret = "Bolt", DeckPump = "Splash", FlareLauncher = "Sparkle", SalvageSub = "Mask",
	SubFrame = "Toolbox", SubDome = "Bubble", SubSonarRig = "Radar", SubCore = "Bolt",
}

-- Free Creator Store pictures still used where the sheet has no icon (Classes button). Logged in docs/assets.md.
Icons.IMAGES = {
	Compass = "rbxthumb://type=Asset&id=48786857&w=150&h=150", -- blue compass (franch112 decal "Compass-icon")
} :: { [string]: string }
Icons.TINT = {} :: { [string]: Color3 } -- sheet icons carry their own colour

-- Emoji (variation selector dropped) -> sheet icon. Several emoji share one icon on purpose: fewer kinds read better.
local BY_EMOJI: { [string]: string } = {
	["❤"] = "Health", ["💚"] = "Health", ["🩷"] = "Health", ["💗"] = "Health", ["💔"] = "BrokenHeart",
	["🍗"] = "Food", ["🍖"] = "Food", ["🍽"] = "Food", ["🍎"] = "Food",
	["💧"] = "Water", ["🚰"] = "Water",
	["🔥"] = "Fire", ["⚫"] = "Ember",
	["🌲"] = "Plank", ["🪵"] = "Plank", ["🟫"] = "Floor",
	["🧴"] = "Plastic", ["⚙"] = "Scrap", ["🔩"] = "Scrap", ["🧶"] = "Rope", ["➰"] = "Rope", ["🪢"] = "Rope",
	["🐟"] = "Fish", ["🐠"] = "FishRed", ["🐡"] = "FishRed", ["🐍"] = "Eel",
	["🎒"] = "Bag", ["📤"] = "Bag", ["🔨"] = "Hammer", ["🛠"] = "Hammer", ["🔧"] = "Wrench",
	["📖"] = "Book", ["📓"] = "Book", ["📒"] = "Book", ["✉"] = "Letter", ["📝"] = "Letter", ["📨"] = "Letter",
	["👥"] = "Crew", ["👤"] = "Crew", ["👨"] = "Crew", ["👧"] = "Crew", ["👦"] = "Crew", ["🧒"] = "Crew",
	["🗺"] = "Map", ["👑"] = "Crown", ["🎩"] = "Crown", ["🎮"] = "Gamepad", ["🕹"] = "Gamepad",
	["🏅"] = "Medal", ["🥇"] = "Medal", ["🎄"] = "Calendar", ["📅"] = "Calendar", ["🗓"] = "Calendar",
	["📜"] = "Scroll", ["📋"] = "Scroll", ["🎧"] = "Headphones",
	["🪓"] = "Axe", ["🍴"] = "Knife", ["🔪"] = "Knife", ["🎣"] = "Rod", ["⚓"] = "Net", ["🥅"] = "Net", ["🪝"] = "Net",
	["🔱"] = "Trident", ["🛶"] = "Trident", ["⚔"] = "Sword", ["🗡"] = "Sword", ["🔫"] = "Target", ["🪖"] = "Shield", ["🤖"] = "Shield",
	["✋"] = "Hand", ["🖐"] = "Hand", ["👋"] = "Hand", ["👐"] = "Hand", ["🤚"] = "Hand",
	["✊"] = "Fist", ["👊"] = "Fist", ["💪"] = "Fist", ["🤏"] = "Fist",
	["🏃"] = "Run", ["🚶"] = "Run", ["🐦"] = "Gull", ["🕊"] = "Gull", ["🦅"] = "Gull", ["🦩"] = "Gull",
	["🤿"] = "Mask", ["💨"] = "Dash", ["⬆"] = "ArrowUp", ["⏫"] = "ArrowUp", ["↑"] = "ArrowUp",
	["⬇"] = "ArrowDown", ["↓"] = "ArrowDown",
	["💰"] = "Coins", ["🪙"] = "Coins", ["💵"] = "Coins", ["💎"] = "Diamond",
	["⭐"] = "Star", ["★"] = "Star", ["🌟"] = "Star", ["☆"] = "Star",
	["🎁"] = "Gift", ["📦"] = "Crate", ["💊"] = "Medkit", ["💉"] = "Medkit", ["🩹"] = "Medkit", ["🏥"] = "Medkit",
	["🔒"] = "Lock", ["🔐"] = "Lock", ["🔓"] = "Unlock",
	["✅"] = "Check", ["✔"] = "Check", ["✓"] = "Check", ["☑"] = "Check",
	["❌"] = "Cross", ["✖"] = "Cross", ["✕"] = "Cross", ["❎"] = "Cross", ["🚫"] = "Cross",
	["➕"] = "Plus", ["❓"] = "Question", ["❔"] = "Question", ["❗"] = "Exclaim", ["❕"] = "Exclaim", ["‼"] = "Exclaim",
	["⚠"] = "Warning", ["💀"] = "Skull", ["☠"] = "Skull", ["🏴"] = "Skull",
	["🌙"] = "Moon", ["🌛"] = "Moon", ["🌜"] = "Moon", ["☀"] = "Sun", ["🌅"] = "Sun", ["🌞"] = "Sun",
	["⏳"] = "Hourglass", ["⌛"] = "Hourglass", ["⏰"] = "Hourglass", ["⏱"] = "Hourglass", ["🕐"] = "Hourglass",
	["📍"] = "Pin", ["🧭"] = "Pin", ["👀"] = "Eyes", ["👁"] = "Eyes", ["🔍"] = "Eyes", ["🔭"] = "Eyes",
	["🚤"] = "Speedboat", ["🛥"] = "JetSki", ["⛵"] = "Sailboat", ["🚢"] = "Sailboat", ["⛴"] = "Sailboat",
	["🌀"] = "Airboat", ["📻"] = "Radio", ["📢"] = "Radio", ["📣"] = "Radio",
	["🧱"] = "Brick", ["🏮"] = "Lantern", ["🔦"] = "Lantern", ["🚧"] = "Barrier", ["🗼"] = "Tower",
	["🛡"] = "Shield", ["🚪"] = "Door", ["🪜"] = "Ladder", ["🚩"] = "Flag", ["⛳"] = "Flag", ["🏳"] = "Flag",
	["🌴"] = "Palm", ["🏝"] = "Palm", ["⛱"] = "Umbrella", ["🌱"] = "Sprout", ["🌻"] = "Sprout", ["🌿"] = "Sprout",
	["🍅"] = "Tomato", ["🥥"] = "Coconut", ["🥫"] = "Can", ["🍪"] = "Cookie", ["🍲"] = "Stew", ["🥣"] = "Stew",
	["🥤"] = "Cup", ["🍦"] = "Cup", ["🧃"] = "Cup", ["🍾"] = "Plastic", ["🪑"] = "Seat",
	["⛽"] = "GasCan", ["🛢"] = "GasCan", ["🚁"] = "Helicopter", ["✈"] = "Helicopter",
	["🦀"] = "Crab", ["🦞"] = "Crab", ["🦎"] = "Lizard", ["🐊"] = "Lizard", ["🐉"] = "Tag", ["🦈"] = "Shark",
	["💡"] = "Bulb", ["🛑"] = "StopSign", ["🪶"] = "Feather", ["🔴"] = "Valve", ["🐚"] = "Shell",
	["🗑"] = "Trash", ["📡"] = "Radar", ["🛰"] = "Radar",
	["💥"] = "Boom", ["☄"] = "Boom", ["💢"] = "Boom", ["✨"] = "Sparkle", ["🎆"] = "Sparkle", ["⚡"] = "Bolt",
	["🌊"] = "Wave", ["💦"] = "Splash", ["🫧"] = "Bubble", ["❄"] = "Snow",
	["🛸"] = "Ufo", ["👽"] = "Alien", ["👾"] = "Alien", ["🔔"] = "Bell",
	["🏠"] = "House", ["🏡"] = "House", ["🏢"] = "House", ["🏫"] = "House", ["🏙"] = "House", ["🏘"] = "House",
	["🚌"] = "Bus", ["🚒"] = "Splash", ["🛟"] = "Lifebuoy", ["🚨"] = "Siren", ["🆘"] = "Siren",
	["🍳"] = "Food", ["🛏"] = "House", ["🏗"] = "Tower", ["🔮"] = "Sparkle",
	["🎉"] = "Party", ["🎊"] = "Party", ["🏆"] = "Trophy", ["🏊"] = "Swim", ["🙋"] = "Help",
	["👆"] = "Point", ["👉"] = "Point", ["🖱"] = "Point", ["💬"] = "Talk", ["🗣"] = "Talk",
	["🎥"] = "Camera", ["🎬"] = "Camera", ["📷"] = "Camera", ["💤"] = "Sleep", ["🎯"] = "Target",
	["🦺"] = "LifeJacket", ["📌"] = "Nail", ["🧰"] = "Toolbox", ["🐾"] = "Paw", ["🐕"] = "Paw", ["🐶"] = "Paw",
	["🔑"] = "Key", ["🗝"] = "Key", ["🛒"] = "Crate", ["🛍"] = "Bag",
	["🤝"] = "Crew", ["👍"] = "Check", ["🦝"] = "Paw", ["♥"] = "Health", ["🥈"] = "Medal", ["🥉"] = "Medal",
	["✚"] = "Plus", ["⛑"] = "Medkit", ["🧯"] = "GasCan", ["👻"] = "Skull", ["🧟"] = "Skull", ["🧛"] = "Skull",
	["🐋"] = "Fish", ["🦐"] = "Crab", ["🏁"] = "Flag", ["🏖"] = "Umbrella", ["🎈"] = "Party", ["📰"] = "Scroll",
	["⏩"] = "Dash", ["🎡"] = "Party", ["🌉"] = "Pin", ["🌫"] = "Dash", ["⛈"] = "Bolt", ["🔊"] = "Headphones", ["🎵"] = "Headphones",
}

local function base(key: string): string
	return (key:gsub("\u{FE0F}", ""))
end

function Icons.Name(key: string): string?
	if CELLS[key] then
		return key
	end
	local a = ALIAS[key]
	if a and CELLS[a] then
		return a
	end
	return BY_EMOJI[base(key)]
end

function Icons.Image(key: string): string?
	local name = Icons.Name(key)
	if name then
		return SHEETS[CELLS[name][1]]
	end
	return Icons.IMAGES[key]
end

-- Points an ImageLabel / ImageButton at the icon. false: there is none (the label is left alone).
function Icons.Set(image: ImageLabel | ImageButton, key: string): boolean
	local name = Icons.Name(key)
	if name then
		local c = CELLS[name]
		image.Image = SHEETS[c[1]]
		image.ImageRectOffset = Vector2.new(c[2], c[3])
		image.ImageRectSize = Vector2.new(CELL, CELL)
		image.ImageColor3 = Color3.new(1, 1, 1)
		return true
	end
	local old = Icons.IMAGES[key]
	if old then
		image.Image = old
		image.ImageRectOffset = Vector2.zero
		image.ImageRectSize = Vector2.zero
		image.ImageColor3 = Icons.TINT[key] or Color3.new(1, 1, 1)
		return true
	end
	return false
end

-- The emoji a name falls back to while its sheet loads.
local function emojiFor(name: string): string?
	for e, n in BY_EMOJI do
		if n == name then
			return e
		end
	end
	return nil
end

function Icons.Put(label: GuiObject, key: string, inset: number?)
	local pic = label:FindFirstChild("Pic") :: ImageLabel?
	local name = Icons.Name(key)
	local hasPic = name ~= nil or Icons.IMAGES[key] ~= nil
	local fallback = if BY_EMOJI[base(key)] then key elseif name then (emojiFor(name) or "") else key
	local textLabel: any = label
	textLabel.Text = fallback
	for _, c in label:GetChildren() do -- outline copies from the old look: the sheet has its outline baked in
		if c:IsA("ImageLabel") and c.Name:match("^Ink%d$") then
			c:Destroy()
		end
	end
	if not hasPic then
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
		made.Parent = label
		made:GetPropertyChangedSignal("IsLoaded"):Connect(function()
			if made.IsLoaded and made.Visible then
				(label :: any).Text = ""
			end
		end)
		pic = made
	end
	local p = pic :: ImageLabel
	Icons.Set(p, key)
	p.ZIndex = label.ZIndex + 2
	p.Visible = true
	if not name and Icons.IMAGES[key] then
		-- Single Creator Store image (not on the baked-outline sprite sheet): draw a crisp dark outline behind it
		for idx, off in { { -2, 0 }, { 2, 0 }, { 0, -2 }, { 0, 2 } } do
			local ink = Instance.new("ImageLabel")
			ink.Name = "Ink" .. idx
			ink.BackgroundTransparency = 1
			ink.AnchorPoint = Vector2.new(0.5, 0.5)
			ink.Position = UDim2.new(0.5, off[1], 0.5, off[2])
			ink.Size = p.Size
			ink.ScaleType = Enum.ScaleType.Fit
			ink.Image = p.Image
			ink.ImageColor3 = Color3.fromRGB(24, 22, 28)
			ink.ZIndex = label.ZIndex + 1
			ink.Parent = label
		end
	end
	if p.IsLoaded or name then -- sheet icons: the sheets are Approved, no emoji left peeking out while they load
		(label :: any).Text = ""
	end
end

-- Emoji and the symbols Roblox draws with its colour-emoji font (stars, ticks, warning signs). Plain arrows (→) stay text.
function Icons.IsEmoji(cp: number): boolean
	return (cp >= 0x1F000 and cp <= 0x1FAFF)
		or (cp >= 0x2600 and cp <= 0x27BF and cp ~= 0x279C and cp ~= 0x2794)
		or (cp >= 0x2B00 and cp <= 0x2BFF)
		or (cp >= 0x2300 and cp <= 0x23FF)
		or cp == 0xFE0F or cp == 0x200D or cp == 0x20E3 or cp == 0x203C or cp == 0x2049 or cp == 0x2139
		or (cp >= 0xE0020 and cp <= 0xE007F)
end

-- The text without emoji (spaces tidied).
function Icons.Strip(text: string): string
	local out = table.create(#text)
	for _, cp in utf8.codes(text) do
		if not Icons.IsEmoji(cp) then
			table.insert(out, utf8.char(cp))
		end
	end
	local s = table.concat(out)
	s = s:gsub("[ \t]+\n", "\n"):gsub("\n[ \t]+", "\n"):gsub("  +", " ")
	return (s:match("^%s*(.-)%s*$") or s)
end

return Icons
