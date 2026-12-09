# Art needed

Placeholders in the game that need real art. Owner of art: brother B / art.
Add a line when you add a placeholder; tick it off when the art is in.

| What | Where it's used | Placeholder now | Notes |
|---|---|---|---|
| Health icon | Survival bars, middle-left HUD (`src/client/SurvivalBars.client.luau`) | Text "HEALTH" | Square, readable at 24 px |
| Hunger icon | Survival bars | Text "HUNGER" | Square, readable at 24 px |
| Thirst icon | Survival bars | Text "THIRST" | Square, readable at 24 px |
| Bar frame + fill textures | Survival bars (220 × 28 px each) | Flat colour bars, rounded corners | 9-slice friendly; red / orange / blue fills |
| Crew panel | Key P, right side (`src/client/CrewPanel.client.luau`) | Dark rounded box, text rows, blue buttons | Leader badge (now "★"); invite pop-up; matches the 4 crew portraits on the left (design.md §8) |
| Raft pieces (core, foundation) | `RaftService` pieces, 4 × 1 × 4 studs | Plain parts, WoodPlanks material, two browns | Core must look different (design.md §5); damaged look at low health would help |
| Build-mode ghost + hint | Key B (`src/client/RaftBuild.client.luau`) | See-through box, text hint | Green = can place, red = can't |
| Floating debris (plank, plastic, scrap) | `DebrisService`, drifts past rafts | Plain parts: brown wood plank, blue plastic cube, grey corroded-metal slab | Readable from 35 studs; a few variants each (barrel, crate, bottle, tyre) |
| Hook + line + throw animation | Key F on aimed debris (`src/client/Hook.client.luau`) | Server Beam (pale rope colour) from player to debris; yellow outline on aimed debris | Hook tool model; throw/reel animation; splash sound |
| Item icons (Plank, Plastic, Scrap) | "+2 Plank" toast now; Inventory (G) later | Text only | Square, 24 px and 64 px |
| Fishing rod + cast/reel animation | Key E (`src/client/Fishing.client.luau`) | No rod; server Beam line from the right hand; red ball bobber | Rod model, bobber, cast + reel animations, splash and bite sounds |
| Reel minigame bar | Right of screen centre during a reel | Dark blue bar, green see-through catch zone, "><>" text fish, yellow progress strip | Fisch-like bar; fish icon per species would be nice |
| Fish (Sardine, Mackerel, Catfish, Eel, Tuna, Moonfish) | Logbook (H) and item icons | Text rows; "???" for uncaught | Picture per fish (silhouette when uncaught), 64 px; night fish should look eerie |
| Fish logbook panel | Key H, screen centre (`src/client/FishLogbook.client.luau`) | Brown box, text rows, green Eat buttons | Waterlogged-journal look (docs/ideas.md #2 "Ship's log") |
| Crafting benches (Bench I "Workbench", Bench II "Workshop") | Raft pieces placed in build mode; `addBenchModel` in `RaftService` | Brown box (I) / grey diamond-plate box (II) on a plank tile, "Bench I · C" floating label | Bench models that read from 30 studs; II looks like an upgrade of I (vise, tools, lamp) |
| Reinforced raft floor | Raft piece, build mode | Grey wood-plank tile | Planks with metal straps/plates |
| Craft panel + item icons (FishingRod, Workbench, Rope, Workshop, Reinforced) | Key C, screen centre (`src/client/CraftPanel.client.luau`) | Dark box, text rows, green/grey Craft buttons | Icons 24 + 64 px; panel style to match the logbook |
| Night mimic (disguise + revealed body) | `MimicService`, workspace.Mimics; drifts in at night | Brown plank part while disguised; black 3 × 3.5 × 3 block with two red neon eyes once revealed; red health bar above | Looks like floating debris until close, then rises out of the water; attack + sink animations; growl, splash and hit sounds; darker screen edges at night (design.md §8) |
| HUD buttons (Bag, Craft, Build, Fish, Map, Crew) | Right edge, 56 × 56 px (`src/client/HudLayout.client.luau`) | Dark rounded squares, text name + key | Icon per button, key letter in a corner; Map greyed until there is a map |
| Hotbar + relic slot | Bottom-centre, 6 × 52 px slots + gold-framed relic slot | Empty dark squares, numbers 1-6, "RELIC" | Slot frame, selected-slot glow, relic frame that stands out |
| Objective line, crew portraits, night edges | Top-centre under the day label; top-left; whole screen at night | Text strip; name + red health bar; black gradient edges | Small objective icon; avatar picture per crew member + alliance badge; nicer vignette |
| Inventory panel | Key G, screen centre (`src/client/InventoryPanel.client.luau`) | Dark box, "Name ×count" text list | Grid of item icons with counts |
| Rare-find tag, card and feed | Over the finder's head (`RareFindService`); card bottom-left, feed top-right (`src/client/RareFind.client.luau`) | Coloured "★ RARE ★" + item name text; dark rounded card with a rarity-coloured border | Badge art per rarity (Rare / Epic / Legendary), item picture on the card, a short sting sound and a shine on the tag |
| Rope debris | Drifts with the other debris (`DebrisService`) | Tan fabric block with Roblox Sparkles | Coiled-rope mesh with a soft glint |
| Objective card + world beam | Card top-left (`src/client/ObjectiveCard.client.luau`); beam on the step's target in the world; pulse on a HUD button | Dark rounded card with a gold border, text only; tall see-through yellow neon cylinder + "!" on top; gold outline pulsing on the button | Card frame + small icon per step, a soft light-shaft beam (fades at the top), a short "step done" chime |
| Ship's log + build tracker | Key J / HUD "Log" button, screen centre (`src/client/ShipsLog.client.luau`); tracker above the right-edge buttons | Tan paper-coloured box, 5 text tabs, text lines; dark tracker box with "✓ / ·" item lines | Waterlogged-journal book (leather cover, stained pages, tab ribbons), page-turn sound, small item icons in the tracker |
| Story intro panels + radio card | Full screen at first join; card top-centre under the day label (`src/client/Story.client.luau`) | Dark-blue overlay, gold title, white text, dot pager, Next/Skip buttons; dark card with gold border, "📻" + typewriter text | One illustration per intro panel (rain on a city, drifting debris, a radio, a raft at dusk); radio icon + static crackle for broadcasts; short theme sting on "Set sail" |
| Pet seagull (perched, flying, on a stranded crate) | Over the raft (`PetService`, workspace.Pets); crate drifts with debris; status chip bottom-centre (`src/client/Pet.client.luau`) | White block body + ball head, grey flat wings, orange beak; brown crate with a "Stranded gull!" tag | Seagull model with flap/glide/perch animations, gull cry, a soggy crate; carried item dangling from the beak; later skins |
| Drowned city + sea surface | All around the raft lane, 260–1100 studs out (`src/client/WaterLevel.client.luau`, workspace.SeaView) | See-through blue flat parts for the sea; plain grey concrete blocks, dark-green waterline bands, a few broken tops and rusty masts | Real drowned-skyline models (offices, a church spire, a stadium rim, signs), wet-stain textures, gulls/birds on rooftops; Terrain water with waves; a slow "water draining" sound when the level drops |
