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
	Wall = { Icon = "🪵", Title = "Wood Wall" }, -- a/raft-levels: the plank wall (same id, old saves keep it)
	MetalWall = { Icon = "🔩", Title = "Metal Wall" }, -- rusty tin wall, strongest (Config.FLOOR_ADDONS)
	Stairs = { Icon = "🪜", Title = "Stairs" }, -- up one level (Config.RAFT_LEVELS)
	Grill = { Icon = "🔥", Title = "Grill" }, -- placed on a floor (Config.FLOOR_ADDONS.Grill -> MachineService)
	CrabTrap = { Icon = "🦀", Title = "Crab Trap" },
	Magnet = { Icon = "🧲", Title = "Magnet" }, -- pulls up scrap (Config.MACHINES.Magnet)
	PrepBench = { Icon = "🍽️", Title = "Food Table" }, -- the pot sets cooked bowls on it (Config.PREP_BENCH)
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
	DeckPump = { Icon = "💦", Title = "Deck Pump Hose" }, -- raft defenses (Config.DECK_DEFENSE), placed on a floor
	FlareLauncher = { Icon = "🎆", Title = "Flare Launcher" },
	Net = { Icon = "🥅", Title = "Net" },
	Crowbar = { Icon = "🔧", Title = "Crowbar" },
	SalvageSub = { Icon = "🤿", Title = "Deepwell Salvage Sub" },
	SubFrame = { Icon = "⚙️", Title = "Sub Hull Frame" },
	SubDome = { Icon = "🫧", Title = "Acrylic Bubble Dome" },
	SubSonarRig = { Icon = "📡", Title = "Sonar & Light Rig" },
	SubCore = { Icon = "🔋", Title = "Deepwell Ballast Core" },
	MarinaHelm = { Icon = "⛵", Title = "Marina Helm" },
	ScrapCompactor = { Icon = "⚙️", Title = "Scrap Compactor" },
	BlueprintBoard = { Icon = "📋", Title = "Blueprint Board" },
	GalleyTripod = { Icon = "🍲", Title = "Galley Tripod" },
	CargoContainer = { Icon = "📦", Title = "Cargo Container" },
	CrewBunk = { Icon = "🛏️", Title = "Crew Bunk" },
	VehicleSlipway = { Icon = "🏗️", Title = "Vehicle Slipway" },
	RadarTower = { Icon = "📡", Title = "Radar Tower" },
	MarinaGenerator = { Icon = "⚡", Title = "Marina Generator" },
	BoathouseCabin = { Icon = "🏠", Title = "Boathouse Cabin" },
	ArmoryBench = { Icon = "🔫", Title = "Armory Bench" },
	HarpoonTurret = { Icon = "🔱", Title = "Harpoon Turret" },
	PlasmaTurret = { Icon = "⚡", Title = "Plasma Turret" },
	Tomato = { Icon = "🍅", Title = "Tomato" },
	Dinghy = { Icon = "🚤", Title = "Dinghy" },
	JetSki = { Icon = "🛥️", Title = "Jet Ski" },
	Airboat = { Icon = "🌀", Title = "Airboat" },
	Coins = { Icon = "💰", Title = "Coins" },
	AirTank = { Icon = "💨", Title = "Air Tank" },
	Medkit = { Icon = "💊", Title = "Medkit" },
	ReviveShot = { Icon = "💉", Title = "Revive Shot" }, -- DownedService: get up by yourself (very rare)
	ScubaGear = { Icon = "🤿", Title = "Scuba Gear" },
	LockPick = { Icon = "🔓", Title = "Lock Pick" }, -- takes another crew's boat (Config.BOAT_THEFT)
	Drumstick = { Icon = "🍗", Title = "Bird Meat" },
	Cookie = { Icon = "🍪", Title = "Cookie" }, -- from Old Gus (PEEK)
	FoodCan = { Icon = "🥫", Title = "Food Can" },
	Coconut = { Icon = "🥥", Title = "Coconut" },
	Stew = { Icon = "🍲", Title = "Fish Stew" },
	MissingBoard = { Icon = "📋", Title = "Missing Board" },
	TrophyClaw = { Icon = "🦀", Title = "Shellback's Claw" }, -- boss trophies (Config.BOSS_TROPHY)
	TrophyValve = { Icon = "🔴", Title = "Big Sal's Valve" },
	TrophyIggy = { Icon = "🦎", Title = "Iggy Statue" },
	TrophyLid = { Icon = "📦", Title = "Big Lid's Keyhole" },
	TrophyFin = { Icon = "🦈", Title = "Shark-Fin Flag" },
	TrophyNeon = { Icon = "💡", Title = "Neon Lamp" },
	TrophyStop = { Icon = "🛑", Title = "Bus Stop Sign" },
	TrophyNoDiving = { Icon = "🐊", Title = "No Diving Sign" },
	TrophyPelican = { Icon = "🪶", Title = "Giant Feather" },
	TrophySail = { Icon = "⛳", Title = "Windmill Sail" },
	TrophyHelmet = { Icon = "🚒", Title = "Fire Helmet" },
	TrophyCart = { Icon = "🛒", Title = "Golden Cart" },
	TrophyLantern = { Icon = "🏮", Title = "Keeper's Lantern" },
	TrophyCrown = { Icon = "👑", Title = "Krewe Crown" },
	TrophyFeather = { Icon = "🪶", Title = "Scorch Feather" },
	TrophyTag = { Icon = "🐉", Title = "Specimen Tag" },
	TrophySantaHat = { Icon = "🎅", Title = "Reactor Sack" },
	Cup = { Icon = "🍦", Title = "Cold Drink" },
	MegaCup = { Icon = "🥤", Title = "Mega Cup" },
	GrilledFish = { Icon = "🐟", Title = "Grilled Fish" },
	SupplyDrop = { Icon = "🚁", Title = "Air Drop" },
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
for _, g in (Config.GUNS and Config.GUNS.List) or {} do
	all[g.Name] = { Icon = g.Icon, Title = g.Title } -- shooters (Config.GUNS)
end
for _, pack in Config.BAG_PACKS or {} do
	all[pack.Item] = { Icon = pack.Icon, Title = pack.Title }
end
for _, stack in Config.BUILD_PIECE_STACKS or {} do
	all[stack.Item] = all[stack.Item] or { Icon = stack.Icon, Title = stack.Label }
end
-- Drinks and floating food carry their own name and icon (a "WaterBottle" in the bag reads "Water Bottle").
for _, list in { Config.DRINK_ITEMS or {}, Config.FLOAT_FOOD_ITEMS or {} } do
	for name, d in list do
		all[name] = all[name] or { Icon = d.Icon, Title = d.Title }
	end
end

-- A short name that fits a small bag square ("Spanish Mackerel" was cut to "Spanish").
local SHORT: { [string]: string } = {
	Mackerel = "Mackerel", SpeckledTrout = "Trout", Tuna = "Tuna", RedSnapper = "Snapper", SalsWrench = "Sal's Wrench",
	GullTraining = "Gull Skill", MissingBoard = "Board", Planter = "Planter", RainCatcher = "Rain Catcher", MetalWall = "Metal Wall", CrabTrap = "Crab Trap", Wall = "Wood Wall",
	DeckPump = "Pump Hose", FlareLauncher = "Flare",
	BarnacleArmor = "Armor", Spear = "Spear", -- fit a craft tile
}

-- What you do with it, in a few easy words (the bag shows it under the item; boss 2026-12-11 "usable or dropped").
local HINT: { [string]: string } = {
	Coins = "Spend at Hank's shop",
	Medkit = "Use to heal. Saves you too",
	ReviveShot = "Gets you back up",
	AirTank = "More air when you dive",
	ScubaGear = "Dive much longer",
	LockPick = "Opens another crew's boat",
	Slingshot = "Shoots birds",
	GullTraining = "Your gull finds rarer fish",
	BigSack = "Your sack holds more",
	FishingRod = "Pick Fish on your bar",
	Dinghy = "Your boat. It waits by the raft",
	JetSki = "Your boat. It waits by the raft",
	Airboat = "Your boat. It waits by the raft",
	Shell = "Trade it",
	SupplyDrop = "Throw it. A crate drops there",
}
local kind: { [string]: string } = {}
for _, g in Config.GEAR_WEAPONS or {} do
	kind[g.Name] = "You fight with this"
end
for _, g in Config.GEAR_ARMOR or {} do
	kind[g.Name] = "You wear this"
end
for _, g in (Config.GUNS and Config.GUNS.List) or {} do
	kind[g.Name] = if (g :: any).NoAmmo then "Shoots! Cools down by itself" else "Shoots! Uses a little Scrap"
end
for _, pack in Config.BAG_PACKS or {} do
	kind[pack.Item] = "A bigger backpack"
end
for _, stack in Config.BUILD_PIECE_STACKS or {} do
	kind[stack.Item] = "Place it on your raft"
end
for name in Config.FISH_TYPES or {} do
	kind[name] = "Hold it to eat, or cook it"
end
for name in Config.DRINK_ITEMS or {} do
	kind[name] = "Drink it"
end
for _, list in { Config.FLOAT_FOOD_ITEMS or {}, Config.BAG_FOOD_HUNGER or {} } do
	for name in list do
		kind[name] = "Eat it"
	end
end

function ItemInfo.Get(item: string): Info
	return all[item] or { Icon = "📦", Title = item }
end

function ItemInfo.Short(item: string): string
	return SHORT[item] or ItemInfo.Get(item).Title
end

function ItemInfo.Hint(item: string): string
	return HINT[item] or kind[item] or "Craft with it at the bench"
end

-- "eat" | "drink" | "throw" | "heal" | nil: what the bag's Use button does with it (FoodService "Use").
function ItemInfo.UseKind(item: string): string?
	if item == "SupplyDrop" then
		return "throw"
	end
	if item == "Medkit" then
		return "heal"
	end
	if (Config.BOATS or {})[item] then
		return "boat" -- ⚓ this one out at the raft (BoatService, Remotes.BoatPick)
	end
	if (Config.DRINK_ITEMS or {})[item] then
		return "drink"
	end
	if (Config.FLOAT_FOOD_ITEMS or {})[item] or (Config.BAG_FOOD_HUNGER or {})[item] then
		return "eat"
	end
	return nil
end

-- Item sections (Config.ITEM_SECTIONS): "Hand" (hotbar, keys 1-0) | "Grab" (carried, sack) | "Backpack" (the bag).
local section: { [string]: string } = {}
local S = (Config :: any).ITEM_SECTIONS or {}
for name in S.Hand or {} do
	section[name] = "Hand"
end
for _, g in Config.GEAR_WEAPONS or {} do
	section[g.Name] = "Hand" -- your best one is the hotbar's weapon slot
end
for name, f in (Config :: any).FOODS or {} do
	if f.Cooked then
		section[name] = "Hand" -- the hotbar's Food slot
	end
end
for name in S.Grab or {} do
	section[name] = "Grab"
end
for name in Config.CARRY_ITEMS or {} do
	section[name] = "Grab"
end

function ItemInfo.Section(item: string): string
	return section[item] or "Backpack"
end

-- "🪵 Plank"
function ItemInfo.Label(item: string): string
	local i = ItemInfo.Get(item)
	return `{i.Icon} {i.Title}`
end

return ItemInfo
