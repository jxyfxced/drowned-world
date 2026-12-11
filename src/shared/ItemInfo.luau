--!strict
-- One icon + a kid-friendly name for every item kind (A-AI 2026-12-09, brother A: "make way better craft menu and all
-- menus"). Menus show "🪵 Plank" instead of "Plank". Gear, packs and pieces come from their own Config tables, so a
-- new weapon/pack/piece needs no change here; add a row below for a new material or food.

local Config = require(script.Parent:WaitForChild("Config")) :: any

export type Info = { Icon: string, Title: string }

local ItemInfo = {}

local BASE: { [string]: Info } = {
	Plank = { Icon = "🌲", Title = "Plank" }, -- newer emoji (🪵 🪢) show as empty boxes in Roblox fonts; 🪓 is the Axe
	Axe = { Icon = "🪓", Title = "Axe" },
	Slingshot = { Icon = "🎯", Title = "Slingshot" },
	GullTraining = { Icon = "🐟", Title = "Gull Training" },
	BigSack = { Icon = "🎒", Title = "Big Sack" },
	Plastic = { Icon = "🧴", Title = "Plastic" },
	Scrap = { Icon = "⚙️", Title = "Scrap" },
	Rope = { Icon = "🧶", Title = "Rope" },
	Reinforced = { Icon = "🧱", Title = "Strong Floor" },
	Torch = { Icon = "🔥", Title = "Torch" },
	Lantern = { Icon = "🏮", Title = "Lantern" },
	Wall = { Icon = "🚧", Title = "Wall" },
	Lookout = { Icon = "🗼", Title = "Tower" },
	Palisade = { Icon = "🛡️", Title = "Log Fence" }, -- B-AI: FLOOR_ADDONS Palisade
	Gate = { Icon = "🚪", Title = "Fence Gate" },
	UpperDeck = { Icon = "🪜", Title = "Upper Deck" }, -- B-AI: FLOOR_ADDONS UpperDeck
	Flagpole = { Icon = "🚩", Title = "Flagpole" }, -- B-AI: crew flag on the raft (Config.RAFT_FLAG)
	Flamingo = { Icon = "🐦", Title = "Flamingo" }, -- decorations (Config.RAFT_DECOR); 🦩 shows as a box
	PalmPot = { Icon = "🌴", Title = "Potted Palm" },
	BeachChair = { Icon = "⛱️", Title = "Beach Chair" },
	Planter = { Icon = "🌱", Title = "Garden Planter" }, -- raft garden (Config.RAFT_GARDEN)
	RainCatcher = { Icon = "💧", Title = "Rain Catcher" }, -- water maker, placed on a floor (Config.FLOOR_ADDONS)
	Tomato = { Icon = "🍅", Title = "Tomato" },
	Dinghy = { Icon = "🚤", Title = "Dinghy" },
	JetSki = { Icon = "🛥️", Title = "Jet Ski" },
	Airboat = { Icon = "🌀", Title = "Airboat" },
	Coins = { Icon = "💰", Title = "Coins" },
	AirTank = { Icon = "💨", Title = "Air Tank" },
	Medkit = { Icon = "💊", Title = "Medkit" },
	ReviveShot = { Icon = "💉", Title = "Revive Shot" }, -- DownedService: get up by yourself (very rare)
	ScubaGear = { Icon = "🤿", Title = "Scuba Gear" },
	Drumstick = { Icon = "🍗", Title = "Bird Meat" },
	Cookie = { Icon = "🍪", Title = "Cookie" }, -- from Old Gus (PEEK)
	FoodCan = { Icon = "🥫", Title = "Food Can" },
	Coconut = { Icon = "🥥", Title = "Coconut" },
	Stew = { Icon = "🍲", Title = "Fish Stew" },
	MissingBoard = { Icon = "📋", Title = "Missing Board" },
	TrophyClaw = { Icon = "🦀", Title = "Shellback's Claw" }, -- boss trophies (Config.BOSS_TROPHY)
	TrophyValve = { Icon = "🔴", Title = "Big Sal's Valve" },
	TrophyIggy = { Icon = "🦎", Title = "Iggy Statue" },
	Cup = { Icon = "🍦", Title = "Cold Drink" },
	MegaCup = { Icon = "🥤", Title = "Mega Cup" },
	GrilledFish = { Icon = "🐟", Title = "Grilled Fish" },
	SupplyDrop = { Icon = "🚁", Title = "Supplies" },
	SupplyCrate = { Icon = "📦", Title = "Supplies" },
	GasSmall = { Icon = "⛽", Title = "Small Gas" },
	GasMedium = { Icon = "⛽", Title = "Gas Can" },
	GasBig = { Icon = "⛽", Title = "Big Gas" },
	Floor = { Icon = "🟫", Title = "Floor" },
	Junk = { Icon = "🗑️", Title = "Junk" },
	FishingRod = { Icon = "🎣", Title = "Fishing Rod" },
	Axe = { Icon = "🪓", Title = "Axe" },
	Radar = { Icon = "📡", Title = "Radar" },
	MilitaryRadar = { Icon = "🛰️", Title = "Army Radar" },
	Sardine = { Icon = "🐟", Title = "Sardine" },
	Mackerel = { Icon = "🐟", Title = "Spanish Mackerel" },
	Catfish = { Icon = "🐟", Title = "Catfish" },
	Sheepshead = { Icon = "🐟", Title = "Sheepshead" },
	Pompano = { Icon = "🐟", Title = "Pompano" },
	Flounder = { Icon = "🐟", Title = "Flounder" },
	SpeckledTrout = { Icon = "🐟", Title = "Speckled Trout" },
	Redfish = { Icon = "🐠", Title = "Redfish" },
	Eel = { Icon = "🐍", Title = "Eel" },
	RedSnapper = { Icon = "🐠", Title = "Red Snapper" },
	Grouper = { Icon = "🐟", Title = "Grouper" },
	MahiMahi = { Icon = "🐠", Title = "Mahi-mahi" },
	Tuna = { Icon = "🐟", Title = "Yellowfin Tuna" },
	Tarpon = { Icon = "🐟", Title = "Tarpon" },
	Moonfish = { Icon = "🐟", Title = "Moonfish" }, -- old saves
	Shell = { Icon = "🐚", Title = "Shell" },
}

local all: { [string]: Info } = table.clone(BASE)
for _, list in { Config.GEAR_WEAPONS or {}, Config.GEAR_ARMOR or {} } do
	for _, g in list do
		all[g.Name] = { Icon = g.Icon, Title = g.Title }
	end
end
for _, pack in Config.BAG_PACKS or {} do
	all[pack.Item] = { Icon = pack.Icon, Title = pack.Title }
end
for _, stack in Config.BUILD_PIECE_STACKS or {} do
	all[stack.Item] = all[stack.Item] or { Icon = stack.Icon, Title = stack.Label }
end

function ItemInfo.Get(item: string): Info
	return all[item] or { Icon = "📦", Title = item }
end

-- "🪵 Plank"
function ItemInfo.Label(item: string): string
	local i = ItemInfo.Get(item)
	return `{i.Icon} {i.Title}`
end

return ItemInfo
