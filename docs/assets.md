# Outside assets in the game

Every Creator Store model/audio/image the AIs use, after the safety check in CLAUDE.md. Studio AI-generated
assets don't need a line unless they are uploaded as their own asset.

| Asset id | Name | Creator | Type | Used where | Checked (scripts removed) |
|---|---|---|---|---|---|
| Mesh 102493152761593, texture 77693966411615 | Shellback body (Studio AI `generate_mesh`, 5000 tris; prompt "Wide flat oval crab torso … three short jointed walking legs on each side, wide smiling mouth line … no pincers, no eyes … stylized chunky toy style, flat bright colors") | Studio AI (this account) | Mesh | `Map.Act1.Stadium.Stadium.Shellback.CrabBody` | No scripts (generated) |
| Mesh 83704386066872, texture 74814875335810 | Shellback big claw (Studio AI `generate_mesh`, explicit parts, kept only "big claw"; prompt "Cartoon crab with one very large open pincer claw raised up, chunky toy style, bright orange-red with cream inner edges") | Studio AI (this account) | Mesh | `Map.Act1.Stadium.Stadium.Arms.Arm2.ClawMesh` | No scripts (generated) |
| Mesh 97450977441570, texture 121218641782320 | Fin the shark (Studio AI `generate_mesh`, 5000 tris, no segmentation; prompt "Long cartoon great white shark, body three times longer than tall, pointed snout, tall triangle dorsal fin … steel blue back and cream white belly, smooth stylized toy style, flat bright colors, swimming straight"); scaled ×1.4 | Studio AI (this account) | Mesh | `Map.Act1.Suburbs.FinPool.Fin.SharkMesh` | No scripts (generated) |
| Mesh 116024791697329 (base) + 88927053940176 (lid), textures 97277449811553 / 117724831486116 | Big Lid's chest (Studio AI `generate_mesh`, 4000 tris, explicit parts "chest base", "chest lid"; prompt "Cartoon pirate treasure chest, wide box shape (wider than tall), red-brown wooden planks with shiny gold metal bands and gold corner caps, curved rounded lid, bright and friendly game style, lid closed"); base stretched to 12.4×7.2×9.3, lid to 12.4×4×9.4 | Studio AI (this account) | Mesh | `Map.Act1.Wreck.LuckyGull.BigLid.ChestMesh`, `BigLid.Lid.LidMesh` | No scripts (generated) |
| Mesh 139831817204220, texture 122585924473705 | Fin HD (detail pass 2026-12-10; Studio AI `generate_mesh`, 16000 tris, prompt "Cartoon blue shark swimming horizontally, long streamlined body lying flat … white belly … kid-friendly game creature"); ×1.43 to 25.9×28×38.9; old SharkMesh/eyes hidden in `Fin.OldLook` | Studio AI (this account) | Mesh | `Map.Act1.Suburbs.FinPool.Fin.SharkMeshHD` | No scripts (generated) |
| Mesh 104858977243067 (base, 12000 tris) + 93389326459447 (lid, 8000 tris), textures 123593746066624 / 83828176341176 | Big Lid HD (detail pass 2026-12-10; Studio AI `generate_mesh`, prompts "Open-topped treasure chest box with no lid, pale golden cream painted wood planks, shiny gold metal corner caps …" / "Curved domed treasure chest lid only, pale golden cream …"); stretched to the old sizes; old meshes kept at Transparency 1 | Studio AI (this account) | Mesh | `BigLid.ChestMeshHD`, `BigLid.Lid.LidMeshHD` | No scripts (generated) |
| Mesh 103641538369444, texture 85000540234028 | Revealed night mimic crate (Studio AI `generate_mesh`, 4000 tris, no segmentation; prompt "Cartoon wooden crate, simple box shape a bit taller than wide, deep purple painted wooden planks with dark iron metal corner caps and bands, bright friendly game style, closed"); stretched to 3.12×3.64×3.12 by code | Studio AI (this account) | Mesh | `MimicService` reveal → `workspace.Mimics.Mimic.CrateMesh` (Config `MIMIC_MESH_ID`/`MIMIC_TEXTURE_ID`) | No scripts (generated) |
| Mesh 122071241721029, texture 99560809295538 | Plastic debris: blue barrel (Studio AI `generate_mesh`, 1500 tris, no segmentation; prompt "Small blue plastic barrel drum lying on its side, faded and scratched, bright friendly game style, closed lid") | Studio AI (this account) | Mesh | `DebrisService` floating debris "Plastic" (Config `DEBRIS_MESHES`) | No scripts (generated) |
| Mesh 83643560617061, texture 70837515674503 | Rope debris: flat rope coil (Studio AI `generate_mesh`, 1500 tris; prompt "Flat round coil of thick tan ship rope, wound in a spiral, lying flat, bright friendly game style") | Studio AI (this account) | Mesh | `DebrisService` floating debris "Rope" | No scripts (generated) |
| Mesh 91416495125237, texture 136060734039313 | Wooden supply crate (Studio AI `generate_mesh`, 1500 tris; prompt "Cartoon wooden supply crate, square box a bit wider than tall, orange-brown wooden planks with darker wood edge frames, bright friendly game style, closed") | Studio AI (this account) | Mesh | `DebrisService` debris "Seagull" (gull's crate) and "Crate" (tanker loot) | No scripts (generated) |
| Mesh 99315328987820, texture 88557019017444 | Scrap debris: rusty corrugated metal chunk with bolts and a bent pipe (Studio AI `generate_mesh`, 1500 tris, no segmentation; prompt "a flat floating piece of rusty scrap metal: a bent corrugated steel sheet with a few bolts and a bent pipe on top, orange rust and grey metal, cartoon style, bright colors"); stretched to 2×1.2×2 | Studio AI (this account) | Mesh | `DebrisService` floating debris "Scrap" | No scripts (generated) |
| Mesh 107679311048999, texture 116315487810051 | Message bottle: green glass bottle lying along Z, neck at +Z (Studio AI `generate_mesh`, 1500 tris; prompt "a green glass bottle lying on its side, long and slim, open neck with no cork, a rolled paper note visible inside, cartoon style, clean simple shape") | Studio AI (this account) | Mesh | `DebrisService` debris "Bottle" (BottleService adds the cork at +Z) | No scripts (generated) |
| Mesh 73614550504452, texture 102756443378062 | Red channel buoy: round float + lattice tower (Studio AI `generate_mesh`, 3000 tris, no segmentation; prompt "cartoon red navigation channel buoy floating at sea: wide round red float at the bottom, a short red lattice tower on top, small dark metal platform at the top, white number painted on the float, stylized low poly game prop"); 3.8×7.6×3.5 | Studio AI (this account) | Mesh | `SceneryKit` KitBuoyRed (client scenery) | No scripts (generated) |
| Mesh 82388493938343, texture 133876642365423 | Green channel buoy (same prompt, green); 6.1×7.6×5.9 | Studio AI (this account) | Mesh | `SceneryKit` KitBuoyGreen (client scenery) | No scripts (generated) |
| Mesh 122071241721029 and 91416495125237 (reused) | AI blue barrel and AI supply crate (listed above) | Studio AI (this account) | Mesh | also `SceneryKit` KitBarrels / KitCrates | No scripts (generated) |
| Mesh 123952389112123, texture 139304107666695 | Old black car tyre lying flat, chunky tread (Studio AI `generate_mesh`, 1500 tris, no segmentation; prompt "an old black rubber car tyre lying flat, worn tread, cartoon style, simple"); 3.4×1.2×3.4 | Studio AI (this account) | Mesh | `SceneryKit` KitTyres "Tyre" ×2 (client scenery) | No scripts (generated) |
| Mesh 116359666114546, texture 103102959123506 | Pink swim ring with white stripes lying flat (Studio AI `generate_mesh`, 1500 tris, no segmentation; prompt "a pink inflatable swim ring lying flat, glossy plastic with white stripes, cartoon style"); 4×0.9×4 | Studio AI (this account) | Mesh | `SceneryKit` KitTyres "Ring" (client scenery) | No scripts (generated) |
| Mesh 73786614590983, texture 100917896448292 | Lucky Gull boat hull: open blue hull with white rim and red bottom (Studio AI `generate_mesh`, 5000 tris, no segmentation; prompt "long empty boat hull only, like a long low canoe-shaped fishing boat with nothing on top: no cabin, no wheelhouse, no mast, no railings, flat brown wooden deck, pointed bow, square stern, dark blue painted sides, thin white stripe near the top edge, rusty red bottom, stylized cartoon"); stretched to 29×16×84 | Studio AI (this account) | Mesh | `Map.Act1.Wreck.LuckyGull.Hull.HullMesh` | No scripts (generated) |
| Mesh 91619781540419 (texture not used) | Heap of gold coins (Studio AI `generate_mesh`, 2000 tris, no segmentation; prompt "A low wide heap of shiny gold coins, a pirate treasure pile spilling out, mound shape much wider than tall, a few coins standing on edge, bright cartoon game style"); the AI texture came out copper-red, so it is used untextured in gold Foil; 6.2/4.8/3.4 wide × 0.36 tall | Studio AI (this account) | Mesh | `Map.Act1.Wreck.LuckyGull.Gold.PileMesh` ×3 | No scripts (generated) |
| Mesh 128271837657521, texture 86757430188376 | Small red wooden rowboat with two plank seats (Studio AI `generate_mesh`, 2000 tris, no segmentation; prompt "small cartoon wooden rowboat, painted hull, open top with two plank seats, stylized low-poly game prop"); stretched to 4×1.8×7 | Studio AI (this account) | Mesh | `Map.Act1.Harbor.Harbor.Props.Rowboat` ×2 | No scripts (generated) |
| (reused) crate 91416495125237, barrel 122071241721029, tyre 123952389112123 (untextured), buoys 73614550504452 / 82388493938343 | Same AI meshes as debris / SceneryKit (art passes 5, 7, 8) | Studio AI (this account) | Mesh | `Map.Act1.Harbor.Harbor`: Props Crate ×7, Drum ×6; Fittings Tire ×18; Buoys BuoyMesh ×4 | No scripts (generated) |
| Mesh 79356680468184, texture 73622281126208 | Silver-blue fish (Studio AI `generate_mesh`, 1000 tris, no segmentation; prompt "a single fresh silver-blue fish lying on its side, simple cartoon game style, fins and tail, low poly"); 0.7×0.6×2.4 | Studio AI (this account) | Mesh | `Map.Act1.Harbor.Harbor.Market.Fish` ×4 | No scripts (generated) |
| Mesh 102966752836392, texture 89499083777769 | Wicker basket of tins, bread and apples (Studio AI `generate_mesh`, 1500 tris, no segmentation; prompt "a small woven wicker basket full of market goods: canned food tins, bread and apples, cartoon game prop, low poly"); 2×1.2×2 | Studio AI (this account) | Mesh | `Map.Act1.Harbor.Harbor.Market.Goods` ×4 | No scripts (generated) |
| Mesh 120827992659612, texture 112031878866791 | Rooftop air-con unit with fan grille (Studio AI `generate_mesh`, 1500 tris, no segmentation; prompt "a rooftop air conditioner unit, grey metal box with a big round fan grille on top and side vents, weathered, cartoon game prop"); 10×5×8 | Studio AI (this account) | Mesh | `Map.Act1.Harbor.Harbor.Roof.ACMesh` ×4 | No scripts (generated) |
| Mesh 113376528628618 (texture 96207329645263 not used) | Ribbed rooftop water tank (Studio AI `generate_mesh`, 1500 tris, no segmentation; prompt "an upright blue plastic rooftop water storage tank, tall cylinder with ribbed sides, round lid on top and a small pipe at the bottom, cartoon game prop"); untextured Deep blue Plastic (its texture still showed grey right after generation); 6×10×6 | Studio AI (this account) | Mesh | `Map.Act1.Harbor.Harbor.Props.WaterTankMesh` ×2 | No scripts (generated) |
| Mesh 138759491059287 (texture 138789884525217 not used) | Cast-iron mooring bollard (Studio AI `generate_mesh`, 800 tris, no segmentation; prompt "a black cast-iron dock mooring bollard, short thick round post with a wider rounded cap on top and a flared base, slightly weathered paint, cartoon game prop, low poly"); untextured black Metal (texture read beige); 1.2×1.6×1.2 | Studio AI (this account) | Mesh | `Map.Act1.Harbor.Harbor.Fittings.Bollard` ×12 | No scripts (generated) |
| Mesh 104637928517130, texture 84339819980446 | Rippled orange cloth flag (Studio AI `generate_mesh`, 800 tris, no segmentation; prompt "a single bright orange cloth flag waving in the wind, rectangular with soft ripples and folds, thin, no pole, cartoon game prop"); 6×4×0.8 | Studio AI (this account) | Mesh | `Map.Act1.Harbor.Harbor.Props.Flag` | No scripts (generated) |
| Mesh 129073403985933, texture 104604510420062 | Corrugated-metal harbor shack with a sloped roof, no door/windows (Studio AI `generate_mesh`, 2000 tris, no segmentation; prompt "a small harbor fishing shack made of painted corrugated metal sheets, long low rectangular box with a gently sloped corrugated roof with a small overhang, plain walls with no door and no windows, weathered rusty edges, cartoon game building, low poly"); turned 90° and stretched to 8.8×11×20.4; textured (teal, red roof) on Shack1, untextured Metal in the old body colour on Shack2..5 | Studio AI (this account) | Mesh | `Map.Act1.Harbor.Harbor.Shacks.ShackN.ShackMesh` ×5 | No scripts (generated) |
| (generated, no single id) | Sunny Bay Gas, a flooded gas station (Studio AI `generate_scene`, meshes on; prompt: "A flooded small-town gas station in a sunny Gulf-coast town like Florida, half under the sea ... canopy with red and yellow stripe and a sign SUNNY BAY GAS, 3 fuel pumps, a convenience store with a flat roof people can stand on, an ice machine, 2 palm trees, a GATOR CROSSING sign, floating tyres, a beach ball, a cooler, a half-sunk pickup truck ... bright, chunky, cartoon style for kids, no studs, anchored, light for phones, no scripts") | Roblox Studio AI | Model (parts + 6 meshes) | `Map.Act1.GasStation` | Yes: the GeneratedLayout script was deleted; no scripts inside; generated terrain cleared |
| (generated) | Splash Cove, a flooded water park (Studio AI `generate_scene`, meshes on; prompt: "A flooded family water park in a sunny Gulf-coast town like Florida, half under the sea ... two twisting slides from a tall tower with a top deck, a giant tipping bucket, a lifeguard chair, an entrance arch SPLASH COVE, umbrellas and loungers, an inflatable flamingo and donut rings, a snack hut roof ... bright, chunky, cartoon, no studs, anchored, no terrain, no scripts") | Roblox Studio AI | Model | `Map.Act1.WaterPark` | Yes: GeneratedLayout script deleted, terrain cleared |
| (generated) | Gator Golf, a flooded mini-golf (Studio AI `generate_scene`, meshes on; prompt: "A flooded tropical mini-golf course ... a huge friendly cartoon alligator statue, a fake volcano, a pirate-ship hole, a windmill, a little lighthouse, giant golf ball and club, a ticket booth roof, a sign GATOR GOLF, palm trees and tiki torches ... bright, chunky, cartoon, no studs, anchored, no terrain, no scripts") | Roblox Studio AI | Model | `Map.Act1.MiniGolf` | Yes: script deleted, terrain cleared, trimmed 1482 → 580 parts |
| mesh 104970195057429, texture 118857412533823 | Studio AI `generate_mesh` (8000 tris), scenery KitRoof / KitRoofFar (Config.SCENERY_KIT_MESHES); prompt: "roof of a flooded small beach house poking out of water: bright coral-red shingle roof with a white chimney and a small round attic window, top of pastel yellow walls; bright, stylized, chunky, cartoon, all ages" | Studio AI | drifting scenery |
| mesh 118291011122939, texture 70549197429062 | Studio AI `generate_mesh` (8000 tris), scenery KitPalms (Config.SCENERY_KIT_MESHES); prompt: "three palm tree tops sticking out of the sea, bright green leaves, short curved brown trunks, a few coconuts; bright, stylized, chunky, cartoon, all ages" | Studio AI | drifting scenery |
| mesh 122560026834133, texture 103047826687415 | Studio AI `generate_mesh` (8000 tris), scenery KitBoat (Config.SCENERY_KIT_MESHES); prompt: "small fishing boat half sunk and tilted, bow sticking up out of water, white hull with a red stripe and a blue cabin; bright, stylized, chunky, cartoon, all ages, no gore" | Studio AI | drifting scenery |
| (generated) | Sunny Bay Pier, a ferris-wheel fun pier on stilts (Studio AI `generate_scene`, meshes on; prompt: "A flooded seaside amusement pier in a sunny Florida beach town, bright cartoon style, smooth rounded shapes ... long wooden boardwalk pier on tall wooden stilts above the water ... a big colorful ferris wheel ... ticket booth, two carnival game booths with striped awnings and stuffed toy prizes, a snack shack with a giant ice cream cone sign, benches, string lights, palm trees in planters, lifebuoys, an entrance arch. No terrain, no water parts, no lighthouse, no people") | Roblox Studio AI | Model | `Map.Act1.Pier` | Yes: GeneratedLayout script deleted, no terrain painted, ProceduralModels unwrapped, trimmed 1471 → 681 parts; arch picture "SUNSHINE TIDE" replaced by SurfaceGui text "SUNNY BAY PIER" |
| (generated, this account) | Ferris wheel (Studio AI `generate_mesh`, 9000 tris max, no segmentation; prompt "A cheerful seaside ferris wheel, bright cartoon style, smooth rounded shapes, high detail, soft bevels, detailed texture. Mint-turquoise round rim with white spokes and small bulb lights, pink A-frame support legs on a base, 8 pastel peach and mint gondola cabins ...") scaled to 87 tall | Studio AI (this account) | Mesh | `Map.Act1.Pier.FerrisWheel.body.WheelMesh` | No scripts (generated) |
| (generated, this account) | RaftPlanks MaterialVariant (Studio AI `generate_material`, WoodPlanks, Regular; prompt "Stylized cartoon raft deck of weathered driftwood planks, medium-dark warm brown, clear plank seams with dark gaps, visible wood grain, small knots and a few iron nail heads, chunky hand-painted game look, bright and friendly, not gritty"). ColorMap 98846789817851, Normal 94355792946334, Roughness 130734885334760, Metalness 117490895707168 | Studio AI | raft pieces + station wood (default.project.json MaterialService) |
| mesh 136646175475150, texture 116056297278090 | Studio AI `generate_mesh` (5000 tris, no segmentation), raft Workbench (Config.STATION_MESHES; generated lying on its back, Tilt 90); prompt: "a wooden workbench table standing upright on the floor: flat wide plank tabletop at the top, four thick legs going down to the ground, a low shelf between the legs, a hand saw and a hammer lying on the tabletop ... smooth rounded shapes, high detail, soft bevels, detailed wood texture, bright stylized cartoon" | Studio AI (this account) | raft core floor (SupplyBenchService) |
| mesh 81433430410123, texture 132392446824155 | Studio AI `generate_mesh` (5000 tris, no segmentation), raft Shredder (Config.STATION_MESHES); prompt: "a short wide squat scrap shredder machine, as wide as it is tall, cube shaped: yellow painted metal box with black and yellow hazard stripes, a big wide dark funnel hopper on top with grinding teeth, a chute on the front, bolts, a red button ..." | Studio AI (this account) | raft core floor (SupplyBenchService) |
| mesh 89443664053010, texture 75627628357084 | Studio AI `generate_mesh` (4000 tris, no segmentation), raft Campfire pit (Config.STATION_MESHES); prompt: "a campfire pit with no flames: a ring of round grey beach stones around a small pile of crossed driftwood logs with charred ends and some ash in the middle ..." | Studio AI (this account) | raft hearth floor (SupplyBenchService) |
| (generated, this account) | Sand island 128322843644458 / tex 106021548357799 (Studio AI `generate_mesh`, 8000 tris; prompt "A small round tropical sand island ... low sand dune with a wide flat walkable top, golden sand, sea-oat grass, smooth grey boulders and shells around the edge ... bright stylized cartoon, no trees, no water") | Studio AI | IslandDune, PalmKey |
| (generated, this account) | Palm tree 78245187387355 / tex 75752430141954 (4000 tris; "A single tall tropical palm tree, curved ringed trunk, bright green fronds, coconuts, bright stylized cartoon") | Studio AI | IslandDune, PalmKey |
| (generated, this account) | Jetty rocks 70424013751173 / tex 105723539702008 (8000 tris; "The end of a stone harbor jetty forming a small rocky islet: big rounded grey granite boulders ... moss and barnacles ... cartoon") | Studio AI | PelicanRock |
| (generated, this account) | Beached rowboat 107799890832687 / tex 86591973766025 (3000 tris; "A small wooden rowboat lying beached, faded blue paint, white stripe, two oars, cartoon") | Studio AI | IslandDune, PalmKey |
| (generated, this account) | Sunny Bay Bus Yard scene (Studio AI `generate_scene`, prompt "A flooded small-town school bus yard, bright sunny cartoon style ... rows of 6 big yellow school buses half sunk ... bus garage with a flat walkable roof ... SUNNY BAY SCHOOLS BUS DEPOT sign ..."): 6 bus meshes + 3 backpack meshes + procedural garage/office/fuel island/fence/sign/hoop/lunchboxes, trimmed 1618 → 251 parts | Studio AI (this account) | `Map.Act1.BusYard` | GeneratedLayout script deleted; no scripts left |
| (generated, this account) | Sunny Bay Mall scene (Studio AI `generate_scene`, prompt "A flooded two-storey suburban shopping mall in a sunny Florida beach town, half under water ... SUNNY BAY MALL sign ... roof car park with 3 parked cars ... rooftop palm planters ... floating loading dock with stairs to the roof ..."): 3 car meshes + 4 palm meshes + procedural gallery/wings/dock/lights, trimmed 751 → 389 parts | Studio AI (this account) | `Map.Act1.Mall` | GeneratedLayout script deleted; no scripts left; kiosk, carts, benches, signs hand-built parts |
| (generated, this account) | Sunny Bay Elementary scene (Studio AI `generate_scene`, prompt "A flooded American elementary school in a sunny Florida beach town ... two-storey red brick school ... ground floor half under water ... flat roof ... outdoor staircase from a floating wooden dock to the roof ... gym with a curved roof ... bell tower ... marquee sign ... half-sunk playground ... floating backpacks ... palm trees"): 5 palm + 3 backpack + 1 slide meshes + procedural school/gym/dock/tower/flagpole/marquee/swings/hoop, trimmed 762 → 475 parts | Studio AI (this account) | `Map.Act1.School` | GeneratedLayout script deleted; no scripts left; marquee text and volcano poster are SurfaceGuis by B-AI |
| (generated, this account) | Big Sal 91550372148168 / tex 119620020314682 (Studio AI `generate_mesh`, 16000 tris; "Big Sal, a huge friendly-scary cartoon building superintendent changed by sea water: wet blue jumpsuit, barnacle arms, glowing water-tank backpack with a red valve wheel, keys, mustache ... all ages, no gore") | Studio AI | HoodBossService (Config HOOD_BOSS) |
| (generated, this account) | Rooftop water tower 140292112649047 / tex 134237628120496 (6000 tris; "rooftop water tower of an old apartment building ... PALMETTO, cartoon") | Studio AI | PalmettoCourts |
| (generated, this account) | Barnacle trash can 123073385015754 / tex 71818847844378 (2500 tris; "dented metal trash can with lid, barnacles and seaweed, cartoon") | Studio AI | Big Sal's Trash Toss |
| (generated, this account) | Aid crates 104466177210296 / tex 109420382562122 (3000 tris; "stack of orange emergency aid supply crates with white cross, on a pallet") | Studio AI | PalmettoCourts |
| (generated, this account) | Hop animation 80234713015652 (Studio AI `generate_animation`, 1 s, in place: "springs up, puts the left hand down at waist height, tucks both knees and swings both legs over to the right side, then lands back on the same spot"). An earlier try, 77422858853699, ran forward 14 studs by itself (root motion), so it is not used | Studio AI | Vault.client (Config VAULT.AnimId) |
| (generated, this account) | Iguana 116196485853566 / tex 117212675187556 (6000 tris max; "cute cartoon green iguana ... spiky crest, orange dewlap, kids game look") | Studio AI | IguanaService (Config.IGUANA_MESH) |
| (generated, this account) | Paddle 120787093686475 / tex 134843518833166 (2000-3000 tris; "a wooden canoe paddle with a blue painted blade and white stripe, chunky cartoon style") | Studio AI | GearService (Config GEAR_WEAPONS) |
| (generated, this account) | Crowbar 88985664370229 / tex 130527610479063 (2000-3000 tris; "a red metal crowbar with a curved hooked end, chunky cartoon style") | Studio AI | GearService (Config GEAR_WEAPONS) |
| (generated, this account) | Boat Hook 138423423316886 / tex 133899272297424 (2000-3000 tris; "a long wooden boat hook pole with a shiny brass hook") | Studio AI | GearService (Config GEAR_WEAPONS) |
| (generated, this account) | Machete 137938088073167 / tex 77787178876634 (2000-3000 tris; "a garden machete with an orange rubber handle and a wide silver blade, kid friendly") | Studio AI | GearService (Config GEAR_WEAPONS) |
| (generated, this account) | Big Sal's Wrench 80771429012063 / tex 86839185177084 (2000-3000 tris; "a huge heavy plumber's pipe wrench, red handle, chrome jaw, barnacles, ring of keys") | Studio AI | GearService (Config GEAR_WEAPONS) |
| (generated, this account) | Swing animation 86856138499345 (Studio AI `generate_animation`, 1 s, in place: "a quick strong one-handed swing with the right arm from up high down across the body, like hitting with a club") | Studio AI | Weapon.client (Config GEAR_SWING_ANIM) |
| 9120415873 | Video Game Effects 4 (SFX), grunt | ProSoundEffects (Creator Store, free) | BossVoices Big Sal reaction noise |
| 74991546350354 | walkietalkie | sintezator78 (Creator Store, free) | BossVoices Shellback speaker crackle |
| 12222216 | classic sword swoosh | Roblox | Weapon.client swing whoosh |
| (generated, this account) | Seabreeze Hotel `generate_scene` meshes: tomato plant 111042719785492 (×8), sunflower 113185886461437 (×8), corn 128288393130145 (×10), palm 77648375238997 (×4), watering can 112976233293872, pool float 133189434527822 | Studio AI | Map.Act1.Gardens |
| (generated, this account) | Sunny Bay Fire Station `generate_scene` meshes: fire truck 139379908131144, hydrant 137467302636119, palm 107665002429519 (×2) | Studio AI | Map.Act1.FireStation |
| (generated, this account) | Sunny Bay Clinic `generate_scene` meshes: ambulance 113371689448866, palm 98772649680893 (×3) | Studio AI | Map.Act1.Clinic |
| (generated, this account) | Sunny Bay SuperMart `generate_scene` meshes: delivery truck 87532740611183, shopping cart 99926104949551 (×5), palm 118605564163846 (×2) | Studio AI | Map.Act1.SuperMart |
| 119371882968877 (+ normal 79218510213327, roughness 136212999932036, metal 136746031809852) | Studio AI generate_material "DeckGold1": "Crisp stylized wooden planks, five straight parallel boards, warm orange-golden pine… two round metal nails at each board end… hand-painted cartoon game" | this account (Studio AI) | MaterialService.RaftPlanks (raft deck + stations) |
| 7743999789 | countdown-beep | complexlint (Creator Store, free) | LobbyHud last-5-seconds beep |
| 9119077419 | Ship Horn Uss Constellation 2 (SFX) | ProSoundEffects (Creator Store, free) | LobbyHud horn when a boat leaves |
| 136065948925381 (+ normal 92094415611630, roughness 105196479096908, metal 109870013040642) | Studio AI generate_material "DeckGold3" (brother A's "4th wood option") | this account | RaftPlanks MaterialVariant |
| 100551514231419, 88658578258778, 116095676334956, 121588188091233, 108264550897418 | log, backpack, book, scroll, axe "Icon Cartoon" | srnatsuno (Creator Store, free) | Icons.luau |
| 115778389886121, 113114870583365, 125916107464931 | fish, build, crown "Outline 256" | HerrorS2 (Creator Store, free) | Icons.luau |
| 13321877099, 13492318033 | heart, water drop | NyamusChan (Creator Store, free) | Icons.luau (tinted) |
| 13312411553 | meat icon | DesignWithMarko (Creator Store, free) | Icons.luau (tinted) |
| 135134834531835 | rope icon | supperburnout280 (Creator Store, free) | Icons.luau |
| 14761436224 | people icon | Svogic (Creator Store, free) | Icons.luau |
| 97251558021176 | 01_fishing_rod_red | jn7jj (Creator Store, free) | Icons.luau |
| 71159256446538 | Mapa icone | emanuel14480 (Creator Store, free) | Icons.luau |
| 9042149515 / 9042150507 | Nostalgic Times (a) / Dark Piano Mystery (b) | APMOfficial (Creator Store, free) | cutscene music |
| 9112775165 / 9114024787 | Earthquake Rumble 1 / Damage Zone Alarm 2 | ProSoundEffects (Creator Store, free) | cutscene Shake / Alert |
| 9040280284 | Powerful Wave (whoosh) | APMOfficial (Creator Store, free) | cutscene shot change |
| 14145843513 | Radio Static 2 | santinoOX98 (Creator Store, free) | cutscene radio/news lines |
| 84997596699744, 81722424040026, 99529431165285, 73373137249563, 123796460581041, 136174424124834 | Studio AI generate_animation (R15): throw+pull, fishing cast, crouch hammer, two bites, drink from bottle, work with hands | this account | Config.ACTION_ANIMS |
| (not used) | 19 Blender icon renders uploaded 2026-12-09 (tools/icons); the heart 76079321981073 was refused by moderation | this account | none: replaced by Store icons |

## 2026-12-09 (A-AI) sound mix + combat
| Id | Name | Creator | Where |
|---|---|---|---|
| 1839821481 | Optimistic Side | APM | day music (AUDIO_MUSIC.Day) |
| 1843867314 | Tension Repeat Drones 29 | APM | night music |
| 9112871350 | Ship Stern Wash 2 | ProSoundEffects | sea loop |
| 9112751340 | British Surf Birds 2 | ProSoundEffects | day surf + gulls |
| 9112764573 | Crickets Night 3 | ProSoundEffects | night |
| 9112889917 | Underwater Ambience 1 | ProSoundEffects | underwater |
| 9113604121 | Bubble Pass By 8 | ProSoundEffects | diving under |
| 9125703162 | Mud Puddle Splash | ProSoundEffects | splash |
| 9114756916 | Hammer Nail Into Wood 25 | ProSoundEffects | placing pieces |
| 9120829478 | Wood Creak 1 | ProSoundEffects | chest opens |
| 1169806635 | Coin Collect 2 | Everyedit (free, no credit needed) | coins, pickups |
| 126976659766267 / 79476956608476 | Hit - Impact - Punch | lorenzosaudiostash | hits / combo finisher |
| 97205761662929 | backhand club swing | Studio AI generate_animation ("fast backhand side swing with a club...") | combo 2 |
| 138790576571586 | overhead smash | Studio AI generate_animation ("big overhead two-handed smash...") | combo 3 |
| 101256906989364 | hit flinch | Studio AI generate_animation ("quick flinch when hit...") | when hurt |
| 135286437949434 | orange fish hook icon (decal 114099995602759, xcrslayer17 "fishing") | Creator Store | Hook toolbar slot |
| 125410429782579 | gold-guard sword icon (decal 121835386151054, ChazzaBloxer) | Creator Store | Fight toolbar slot |
| 73284169765098 (tex 95788097180514) | Fishing Spear | Studio AI generate_mesh ("stylized chunky handmade fishing spear, wooden shaft, blue rope grip, metal trident tip, orange rope") | starter weapon |
| 71989506353505 / 86698256685881 / 118161657594055 (tex 70967232738698 / 76652555628867 / 96392479996691) | Gull body / left / right wing | Studio AI generate_mesh ("a cute stylized cartoon seagull flying, wings spread out", segmented) | sky birds |
| 78531425469718 / 108326327437816 / 137287471602282 (tex 133172530378996 / 101748485857706 / 94104890039893) | Pelican body / wings | Studio AI generate_mesh ("a cute stylized cartoon brown pelican flying, wings spread out", segmented) | sky birds |
| 137369649359738 / 85220372660945 / 138817382889211 (tex 104462768397260 / 75666694325075 / 118840326855349) | Cormorant body / wings | Studio AI generate_mesh ("a cute stylized cartoon black cormorant flying, wings spread out", segmented) | sky birds |
| 77146949057450 | cheer | Studio AI generate_animation ("a person stands in place and cheers, raising both arms high above the head twice, excited") | opening movie |
| 108177242793425 | scared | Studio AI generate_animation ("a person stands in place, gets scared, stumbles and covers the head") | opening movie |
| 122438483411375 | wake up | Studio AI generate_animation ("a person lying on the ground slowly sits up, stands up, stretches") | opening movie |
| 92964283785804 | radio + point | Studio AI generate_animation ("a person stands in place holding a radio to the right ear, then points forward with the left arm") | opening movie |
| 293066161 | trident icon (decal 293066162, TemplarJackal) | Creator Store | Fight toolbar slot (replaces 125410429782579) |
| 125354720681583 | stray dog mesh (texture 132694019524699) | Studio AI generate_mesh ("friendly cartoon stray dog...") | DogService (Config DOGS.Mesh); hidden on clients by AnimalRigs.client (the jointed Dog is drawn instead) |
| 2510196951, 2510197257, 2510202577, 2510198475, 2510197830, 2510195892, 2510192778, 2510199791, 2510201162 | Rthro animation pack (idle x2, walk, run, jump, fall, climb, swim, swim idle) | Roblox (free) | how every player moves (Config MOVE.Anims); the two Rthro idles are no longer used (2026-12-12) |
| 507766388 | Roblox default R15 idle (gentle breathing; already listed below for the opening movie) | Roblox (free) | also the one idle loop when you stand still (Config MOVE.Anims.idle) |
| 2506281703, 507766388, 507767714, 507777826 | Roblox default sit, idle, run, walk | Roblox (free) | actors in the opening movie (Config CUTSCENE_ANIMS) |
| 107897375879109 (tex 138643937763805) | Fishing Spear v2 (trident) | Studio AI generate_mesh ("stylized chunky cartoon fishing trident: one long straight wooden pole, at the TOP end only three short shiny silver metal prongs..., the BOTTOM end is a plain rounded wooden cap, blue rope wrapped grip") | starter weapon; replaces 73284169765098, which had a spear tip on one end and a fork on the other |
| 82743867083736 (tex 104490346213092) | Deepwell oil rig (opening movie) | Studio AI generate_mesh ("stylized chunky cartoon offshore oil drilling rig ...: four thick bright yellow legs, square grey deck, tall red and white striped lattice derrick, small blue cabin, helipad, toy-like colors", 10000 tris) | Config CUTSCENE_RIG_MESH, CutsceneSets rig() |
| 84860281154701 (tex 115999181414496) | lobby palm tree | Studio AI generate_mesh ("stylized chunky cartoon palm tree ..., bright toy-like colors") | Config LOBBY_MESHES.Palm, LobbyWorld |
| 99113702158609 (tex 137301954863957) | lobby lifeguard tower | Studio AI generate_mesh ("stylized chunky cartoon beach lifeguard tower ...") | Config LOBBY_MESHES.Lifeguard, LobbyWorld |
| 131356969849006 (tex 73205621321111) | lobby ferry (one behind each dome) | Studio AI generate_mesh ("stylized chunky cartoon small passenger ferry boat ...") | Config LOBBY_MESHES.Ferry, LobbyWorld |
| 135812913244231 (tex 119852233481637) | Crew Jobs beach shack | Studio AI generate_mesh ("stylized chunky cartoon beach shack shop booth: open front counter, striped turquoise and white awning, wooden plank walls painted coral, a surfboard leaning on the side ...") | Config LOBBY_MESHES.Shack, LobbyWorld |
| 84803726628254 | anim Lean (forearms on a rail, looks out at the sea) | Studio AI generate_animation | Config CUTSCENE_ANIMS.Lean, opening party |
| 116035757803682 | anim Talk (chats, hand gestures, nods) | Studio AI generate_animation | CUTSCENE_ANIMS.Talk, opening party |
| 139116118337096 | anim Clap | Studio AI generate_animation | CUTSCENE_ANIMS.Clap, opening stage |
| 106510932126940 | anim Photo (phone up, taking photos) | Studio AI generate_animation | CUTSCENE_ANIMS.Photo, opening stage |
| 108286476318452 | anim Speech (mic at mouth, sweeping arm) | Studio AI generate_animation | CUTSCENE_ANIMS.Speech, Mr. Garrison on stage |
| 507771019 / 507770818 / 507770453 | Dance / Laugh / Point | Roblox's own R15 emotes (free in every game) | CUTSCENE_ANIMS Dance, Laugh, Point |
| 138531857238243 (tex 115896080991133) | Rain Catcher barrel | Studio AI generate_mesh | MACHINE_MODELS.RainCatcher |
| 118566806999354 (tex 85880587236872) | Crab Trap cage | Studio AI generate_mesh | MACHINE_MODELS.CrabTrap |
| 132187865690219 (tex 113986598328016) | Grill (cut oil drum) | Studio AI generate_mesh | MACHINE_MODELS.Grill |
| Mesh 80029352027073, texture 78182499119862 | Alligator (Studio AI `generate_mesh`, 6000 tris, no segmentation; prompt "Long low alligator lying flat on its belly, fully stretched out horizontally like a log … olive green skin, pale yellow belly, cartoon style, smooth rounded shapes, high detail"); scaled ×1.4 to 3×1.96×9.5 by code | Studio AI (this account) | Mesh | `GatorLook.Build` (Config `GATOR_LOOK`), for HunterService | No scripts (generated) |
| Mesh 118486900864888, texture 115550830576554 | Movie sedan (Studio AI `generate_mesh`, 8000 tris, no segmentation; prompt "modern 4-door family sedan car, smooth rounded body, glossy paint, tinted windows, chrome trim, alloy wheels, headlights and tail lights, stylized bright game style, clean shapes, front of the car pointing forward") | Studio AI (this account) | Mesh | `Config.CUTSCENE_CARS[1]` (intro movie cars) | No scripts (generated) |
| Mesh 98666155734904, texture 137148770913639 | Movie SUV (Studio AI `generate_mesh`, 8000 tris; prompt "modern compact SUV car, tall boxy rounded body, glossy paint, dark tinted windows, roof rails, black alloy wheels, LED headlights, stylized bright game style, clean shapes") | Studio AI (this account) | Mesh | `Config.CUTSCENE_CARS[2]` | No scripts (generated) |
| Mesh 81612292185511, texture 80968211646509 | Hank's pickup (Studio AI `generate_mesh`, 8000 tris; prompt "modern pickup truck, four doors, open cargo bed at the back, glossy paint, chrome grille, big black wheels, stylized bright game style, clean shapes") | Studio AI (this account) | Mesh | `Config.CUTSCENE_CARS[3]` (the car that rolls at Max) | No scripts (generated) |
| Mesh 134571873151507, texture 105164135140387 | Mo's ice cream truck (Studio AI `generate_mesh`, 8000 tris; prompt "cute modern ice cream truck van, white body with pink and mint stripes, big ice cream cone sign on the roof, serving window on the side, round headlights, stylized bright game style") | Studio AI (this account) | Mesh | `Config.CUTSCENE_CARS[4]` | No scripts (generated) |
| Avatars (meshes + SurfaceAppearance, ids inside the file) | Movie cast (Studio AI `generate_avatar`, pipeline "npc": clothes baked into the body, R15): Max, Rosa, Grandpa Joe, Coach Dale, Nurse June, Mo, Hank and others; prompts in `docs/story.md` cast list | Studio AI (this account) | Model | `assets/CutsceneActors.rbxmx` → `ReplicatedStorage.CutsceneActors` (movie `townie()`, and CampService helpers at sea) | No scripts (checked by tools/extract-actors.py) |
| Mesh 135102681465684, texture 118862010650000 | Snapper (Studio AI `generate_mesh`, 6000 tris; prompt "cute cartoon crab with a few small teal coral bumps on its shell, big friendly eyes, bright orange, toy game style") | `Config.MUTANTS.Lines.Crab[1]` |
| Mesh 77549199942232, texture 90165059117491 | Clawster (Studio AI `generate_mesh`, 8000 tris; prompt "cartoon crab with one huge claw, teal coral and barnacles growing on its shell, glowing teal eyes, chunky toy style") | `Crab[2]` |
| Mesh 131675690020093, texture 77934586540563 | Tank Crab (Studio AI `generate_mesh`, 10000 tris; prompt "giant chunky cartoon crab covered in a thick coral shell like armour, glowing teal cracks, big claws, toy game boss style") | `Crab[3]` |
| Mesh 139858885779911, texture 137011345030585 | Bandit (Studio AI `generate_mesh`, 6000 tris; prompt "cute cartoon raccoon with a few teal coral bumps on its back, mask face, toy game style") | `Raccoon[1]` |
| Mesh 90098819336671, texture 77425034226219 | Coral Coon (Studio AI `generate_mesh`, 8000 tris; prompt "cartoon raccoon with teal coral growing along its back and tail, glowing teal eyes, chunky toy style") | `Raccoon[2]` |
| Mesh 76268672775229, texture 140308535295253 | Brute Coon (Studio AI `generate_mesh`, 10000 tris; prompt "big chunky cartoon raccoon standing tall, covered in coral armour, glowing teal eyes, toy game boss style") | `Raccoon[3]` |
| Catalog shirts, pants, hair, faces (ids in `src/shared/NpcLooks.luau`) | Free classic clothing and Roblox hair/faces worn by NPCs through HumanoidDescription (not owned or resold; the brothers may swap any id) | every NPC, helper and Soggy |
| Audio 9120417632, 9125651619, 9114029937, 9113957586, 9116659157 | Pro Sound Effects (Roblox-licensed): grunt, big-hit yell, pained gasp, crab claw clicks, steel plate hit | `Config.AUDIO_SFX` Grunt, GruntBig, Gasp, CrabClick, Clang |
| Audio 109819443674858 (nightmaregamer410), 106265129561095 (railfanning_matrix63), 95722591785076 (Zelgraz), 82717166507256 (nicenameforalt), 3136676504 (Zed_Fox) | Free Creator Store sounds: zombie groan, small animal squeak, snake hiss, dog growl, dog sniffing | `Config.AUDIO_SFX` Groan, Squeak, Hiss, Growl, Sniff |
| Studio AI mesh 113659630524209 (tex 124063749296491) | "a plastic water bottle lying on its side, clear light blue bottle with a bright blue cap and a white label with a blue water drop, stylized chunky cartoon style" | `Config.DEBRIS_MESHES.WaterBottle` |
| Studio AI mesh 77970948536192 (tex 105802520599277) | "a tall insulated steel travel tumbler cup with a big side handle, flat lid and a straw, bright glossy turquoise, silver rim, no logo, stylized chunky cartoon style" | `Config.DEBRIS_MESHES.MegaCup` |
| Creator Store image 17679796949 "icons/PlaceHolder/gold_medal" (The C O O L People) | Dock Badges button | Icons.Medal (rbxthumb link) |
| Creator Store image 117288212045826 "Calendar Icon" (Medo Hub) | Dock Calendar button | Icons.Calendar (rbxthumb link) |
| Creator Store image 7059346386 "Gear/Settings/Options Icon" (Mwystik) | Dock Settings button, tinted blue | Icons.Gear (rbxthumb link) |
| Studio AI MaterialVariant "RaftRope" (color 102915814617192, normal 123121379685274, rough 72116402704958, metal 83616826090402) | "thick twisted hemp rope surface seen up close: diagonal twisted strands of coarse natural tan fibres, clear spiral grooves between strands, warm sandy brown, stylized bright game texture, tileable" | raft rope lashings and knots (default.project.json; RaftDeck fallback) |
| Creator Store audio 134954058497351 "male_yawn_1" (CoolShk3d) | wake-up yawn | `Config.AUDIO_SFX.Yawn` |
| Creator Store audio 115965873098851 "Exhale" (NNTTWW7) | wake-up breath out | `Config.AUDIO_SFX.Exhale` |
| Studio AI animations 96957259319325 (lie flat) + 88305631841349 (sit up, look around, stand) | "a person lies flat on their back..., sits up, looks at both hands, looks left and right, then stands up" | wake-up on the raft (`Config.WAKE_ANIMS`) |
| Studio AI animation 99741967148552 | "a person stands in place leaning slightly forward and stirs a big pot..." | stirring the pot (`Config.POT_STIR_ANIM`) |
| Creator Store audio 551546110 "Snowstorm" (ZacAttackk) | soft wind loop all game | `Config.AUDIO_AMBIENCE.Wind` |
| Creator Store audio 9114374050 "Fast Pass By Airy Whooshes Windy 10" (ProSoundEffects) | skipping the wake-up | `Config.AUDIO_SFX.Whoosh` |
| Catalog (free) 116755543753352 "Summer Sunglasses", 93014436321898 "White Glasses", 75860614660627 "Red Retro Glasses", 80713227268380 "Tower-Tool Belt Accessory" | Rosa, Nurse June, Grandpa Joe, Hank | `NpcLooks` Wear |
| Catalog shirt 92363826850916 "Red Polo Shirt" (Pyaqy) | Coach Dale (replaces a shirt with a real sports logo) | `NpcLooks` |

## 2026-12-10 (A-AI) boats (Studio AI, generate_mesh)
| Id | Name | Creator | Where |
|---|---|---|---|
| 118565618655990 | DinghyLook | Studio AI: "Small white fishing dinghy rowboat with a red stripe, two wooden bench seats, small outboard motor..." | `Map.Act1.Vehicles`, tag `BoatLook`, `BoatService` |
| 114180928283041 | JetSkiLook | Studio AI: "Bright yellow and blue jet ski personal watercraft, long saddle seat, handlebars..." | `Map.Act1.Vehicles`, tag `BoatLook`, `BoatService` |
| 96698458855997 | AirboatLook | Studio AI: "Florida swamp airboat, flat aluminium teal hull, raised driver chair, big round orange fan cage..." | `Map.Act1.Vehicles`, tag `BoatLook`, `BoatService` |

Round 2 (A-AI 2026-12-10, brother A: "find better boats not the studs"); these replace the three above in `Map.Act1.Vehicles`.
All Studio AI `generate_mesh`, no segmentation, prompts end "stylized cartoon look, smooth rounded shapes, high detail,
soft bevels, detailed texture, bright colors, kid-friendly, no studs". Creator Store boats were looked at first and
not used: copies of other games' boats, scripts inside, or dull grey.

| Id | Name | Prompt (start) | Where |
|---|---|---|---|
| 117782575618201 | DinghyLook (9000 tris) | "a small Florida fishing skiff with an outboard motor, white fiberglass hull with a bright red stripe..." | `Map.Act1.Vehicles`, tag `BoatLook`, `BoatService` |
| 137176966977635 | JetSkiLook (9000 tris) | "a sporty two-seat jet ski personal watercraft, glossy sunshine yellow and ocean blue body..." | same |
| 124542275608505 | AirboatLook (10000 tris) | "a Florida swamp airboat, flat teal aluminum hull, tall raised driver chair at the back in front of a big round caged propeller fan..." | same |
| 139173485811902 | TraderLook (10000 tris) | "a friendly Gulf-coast shrimp boat used as a floating shop, white hull with a red stripe, small wheelhouse cabin..., striped awning..." | same, `Kind` "Trader", `TraderService` (Captain Lou's Miss Sunny) |
| Studio AI generated mesh 135315832758646 + texture 77866218567668 "white motor dinghy" (B-AI) | crew Dinghy (BoatService) | `Config.BOAT_LOOK` |
| 2026-12-10 | 106290312906258 | Game thumbnail "Beat the Boss" | A-AI (in-game shot + text) | Game page thumbnail (Experience Detail Page); file docs/thumbnails/thumb-2-boss.jpg |
| Animations 82479982614908 (Sal Busy), 115644309115055 (Notice), 103827613185770 (person idle scratch/look), 103755596571699 (Slack), 97766454581542 (WakeUp) | Studio AI `generate_animation` | ours | Animation | HoodBossService, CreatureLife, HelperJobService | n/a (no scripts) |
| Big Sal avatar (15 MeshParts + SA colour maps, ids in src/shared/Rigs/BigSalRig.luau) | Studio AI `generate_avatar` ("heavy grumpy building superintendent, red cap, grey mustache, navy overalls, tool belt, cartoon") | ours | Avatar meshes | HoodBossService (rebuilt from data) | n/a |
| Mesh 81529422938467, texture 120665222437598 | Glowjaw head (Studio AI `generate_mesh`, 9000 tris, "cartoon deep-sea fish head, big round yellow eyes, wide grin with white teeth, bright blue") | ours | Mesh | NightHunter.client | n/a |
| Mesh 93188858432378 / tex 93398886941325; mesh 80290668014266 / tex 82438377606718 | Dolphin, sea turtle (Studio AI `generate_mesh`, cartoon, ~6000 tris) | ours | Mesh | SurfaceLife.client | n/a |
| Mesh asset 112698534473198 (lattice mast section, texture dropped), mesh asset 138316817521213 (market stall table) | Studio AI `generate_mesh` (5000 / 6000 tris, cartoon) | ours | Mesh | Drowned World `Map.Act1.Harbor.Harbor` RadioMast.MastMesh, Market.TableMesh | n/a (no scripts) |
| Audio 9113467357 | Boat Horn Short Long Blasts 1 (SFX) | ProSoundEffects | Audio | `AUDIO_SFX.Horn`, TraderLife.client (Lou's hello) | audio only, no scripts |
| Animation 507770239 | R15 wave (Roblox default emote) | Roblox | Animation | `TRADER_LIFE.WaveAnim`, TraderLife.client | n/a |
| Mesh 104443964525154 / tex 135451239659414; 113506183651286 / 82291161811191; 130731487883354 / 120254541395871 | Crab line: Snapper, Clawster, Tank Crab ("gigantic king crab ... teal shell, coral spikes, eye stalks", Studio AI `generate_mesh`, 6000–12000 tris) | ours | Mesh | `MUTANTS.Lines.Crab` | n/a |
| Mesh 99080899202754 / tex 125989942908624; 124958753053770 / 122468578819458; 115918676213845 / 119123581748577 | Raccoon line: Bandit, Coral Coon, Brute Coon (Studio AI `generate_mesh`, cartoon) | ours | Mesh | `MUTANTS.Lines.Raccoon` | n/a |
| Mesh 133596853348787 / tex 110862319838861 | Toothy wooden crate mimic with tongue and glowing eyes (Studio AI `generate_mesh`) | ours | Mesh | `MIMIC_MESH_ID` / `MIMIC_TEXTURE_ID` | n/a |
| Mesh 129520629175444 / tex 131802913195025; 76757283848248 / 76414337117808 | Barnacle cluster, hanging seaweed (Studio AI `generate_mesh`) | ours | Mesh | `MUTANTS.BarnacleMesh` / `SeaweedMesh` (Soggy dressing) | n/a |
| Images 120894745564155, 80062852860624, 124848105862558, 78704248687646 (Story2_1_Rig / 2_Flood / 3_Mimics / 4_Mom.png, SunnyBayUploads/storyboard2, uploaded 2026-12-14 via the real place window) | Story board press photos v2: Blender Cycles stills (storyboard.py, reusing the game's Palm/Oak and Dolphin models) + tools/storyboard_grade.py | ours | Image | `STORY_BOARD.Panels` (to replace the row below) | n/a |
| Images 124369883798688, 82471887588154, 98686067852644, 82109285788478 | Comic board panels: test-place shots (rig, flooded street lamps, crate mimic, raft) run through a posterize + ink filter (PIL) | ours | Image | `STORY_BOARD.Panels` | n/a |
| Meshes 137168101507807 / 124434703226394 / 137689554348529 (Water Still L1–3), 92077042395583 / 91200790016993 / 109180749333713 (Catch Net L1–3), 103251131437907 / 73883948723225 / 113316513584298 (Radio L1–3), 84423441035292 / 75621054659047 (Grill L2–3), textures in Config | Machine level models (Studio AI `generate_mesh`, 4000–6000 tris, no segmentation, "chunky toy style": L1 scrappy, L2 sturdy, L3 shiny deluxe) | Studio AI (this account) | Mesh | `Config.MACHINE_MODELS` (WaterStill, CatchNet, Radio, Grill.Levels) | No scripts (generated) |
| Animations 74915395070697 (Throw), 95664623391352 (Cast), 116133350868520 (Reel) | Studio AI `generate_animation` (R15): overhand throw with a step; two-hand rod cast; lean back and pull in a catch | ours | Animation | `ACTION_ANIMS` (ActionAnims.luau) | n/a |
| 9120262464 | "Tree Limb Drop To Ground Smaller 4" (Pro Sound Effects) | Roblox / PSE | Audio | `AUDIO_SFX.FireLog` (drop in fire) | n/a |
| 9117127625 | "Nose Hair Trimmer 11" (Pro Sound Effects), pitched down to a grinder | Roblox / PSE | Audio | `AUDIO_SFX.Shred` | n/a |
| 9113563538 | "Box Grab Department Store Type 19" (Pro Sound Effects) | Roblox / PSE | Audio | `AUDIO_SFX.Store` | n/a |
| 9120951616 | "Wood Pound Dirt Two Wood Poles 21" (Pro Sound Effects) | Roblox / PSE | Audio | `AUDIO_SFX.Chop` (axe, not used yet) | n/a |
| 9120964780 | "Wood Splinter 1" (Pro Sound Effects) | Roblox / PSE | Audio | `AUDIO_SFX.WoodBreak` (not used yet) | n/a |
| 132457128699700 | "glass_shatter_07" (Creator Store, free) | Creator Store | Audio | `AUDIO_SFX.GlassBreak` (not used yet) | n/a |
| Mesh 81714402661786 / tex 114466467230712 | Plank bundle: three boards tied with rope, lying flat (Studio AI `generate_mesh`, 3000 tris, no segmentation: "a small flat raft section lying horizontally ... three long wooden boards side by side ... rope band ... chunky stylized toy style") | Studio AI (this account) | Mesh | `Config.PLANK_MESH` (PlankLook) | n/a |
| Mesh 123010745683821 / tex 125255676106007 (package 121124054442155) | Axe: "a chunky cartoon wood-chopping axe, straight wooden handle standing upright, red painted steel axe head ... toy style" (Studio AI `generate_mesh`, 3000 tris) | Studio AI (this account) | Mesh | `Config.CHOP.AxeMesh`, Icons.Axe (thumbnail) | n/a |
| Mesh 127386463372025 / tex 102976194871315 (package 88186914476797) | Deep Light saucer: "a flying saucer UFO shaped like a glowing deep-sea jellyfish, dark teal dome, cyan rim lights, short glowing tentacles ... toy style" (Studio AI, 12000 tris) | Studio AI (this account) | Mesh | `Config.ALIENS.Mesh` | n/a |
| Mesh 80236799037767 / tex 78975116478115 | Deepling: "a small cute-creepy deep-sea alien ... huge glowing cyan eyes ... toy style" (Studio AI, 8000 tris) | Studio AI (this account) | Mesh | `MUTANTS.Lines.Deepling` stage 1 | n/a |
| Mesh 106084311484690 / tex 110463344026894 | Deep Warrior: "a tall deep-sea alien warrior ... anglerfish lure ... toy style" (Studio AI, 9000 tris) | Studio AI (this account) | Mesh | `MUTANTS.Lines.Deepling` stage 2 | n/a |
| Mesh 127295830633321 / tex 113839455293842 (package 107446941003115) | Deep Brute: "a huge hulking deep-sea alien brute ... glowing chest core ... coral spikes ... toy style" (Studio AI, 10000 tris) | Studio AI (this account) | Mesh | `MUTANTS.Lines.Deepling` stage 3 | n/a |
| Mesh 103878407405865 / tex 133555179446621 (package 76800587656626) | Butter knife: "a simple kitchen butter knife, rounded silver blade ... chunky handle, toy style" (Studio AI, 3000 tris) | Studio AI (this account) | Mesh | `GEAR_WEAPONS` ButterKnife, Icons.Knife | n/a |
| Mesh 78291672037618 / tex 111025492690117 (package 107628449795227) | Mothership: "a giant alien mothership shaped like a huge glowing deep-sea jellyfish ... toy style" (Studio AI, 16000 tris) | Studio AI (this account) | Mesh | `ALIENS.Mother` | n/a |
| Meshes 87107731667253, 137208840099406, 127401151701922, 136425909738899, 72791886658221 / tex 116677658682603, 126961522693358, 119512756906487, 112753070338917, 112865323397016, 116334868065639 | Deepling cute (mint/teal) and evil-cute (purple, red eyes) re-textures (Studio AI generate_texture) | Studio AI (this account) | Mesh + texture | `MUTANTS.Lines.Deepling` | n/a |
| Mesh 97734455081001 / tex 74429215314183 (package 70844660385780) | Starter backpack: "a small cute adventure backpack for a kid, orange canvas, teal pocket ... toy style" (Studio AI) | Studio AI (this account) | Mesh | `BACKPACK_LOOKS.Starter/School` | n/a |
| Mesh 95518115576258 / tex 119980077196134 (package 98433254057747) | Hiking backpack: "a big hiking backpack, green canvas, rolled red sleeping bag ... toy style" (Studio AI) | Studio AI (this account) | Mesh | `BACKPACK_LOOKS.Hiking` | n/a |
| Meshes 126058439449781, 95775391337195, 89968451788292, 125779502536327, 127401151701922 / tex 126099598839806, 115473828071685, 108961540842728, 96101957156212, 110891323354697, 97758228339403 | Deepling kawaii (cute) and >:3 (attack) re-textures (Studio AI generate_texture) | Studio AI (this account) | Mesh + texture | `MUTANTS.Lines.Deepling` | n/a |
| Mesh 137477739492990 / tex 78242688769723 (package 128065467156531) | Plain backpack: "a plain everyday school backpack, simple rounded rectangle shape, one zipper front pocket, two shoulder straps, solid navy blue fabric ..." (Studio AI); its thumbnail is the Backpack button icon | Studio AI (this account) | Mesh | `BACKPACK_LOOK`, Icons.Backpack | n/a |
| 9113803661 | Church Bells 3 (SFX) | ProSoundEffects (Roblox licensed library) | church bell, ExploreService |
| Audio 116028889166618, 75982487060381, 92705710431057, 76286399907074 | "footstep wood 1-4" | Robloxmastermanyay | Audio (free) | `FOOTSTEPS.Sets.Wood` | n/a |
| Audio 129956418693357, 110522236020035, 135037154891351 | "footstep grass 1/3/4" | Robloxmastermanyay | Audio (free) | `FOOTSTEPS.Sets.Soft` | n/a |
| Audio 9125818616 | "Robot Footsteps Walking Slowly Metal Surface 1" | ProSoundEffects | Audio (free) | `FOOTSTEPS.Sets.Metal` | n/a |
| Audio 87061775498714 | "Concrete Footstep" | IDogeffI | Audio (free) | `FOOTSTEPS.Sets.Stone` | n/a |
| Audio 98912102275037 | "Sand Footstep" | Alexander366352wewq | Audio (free) | `FOOTSTEPS.Sets.Sand` | n/a |
| Audio 127535679679925, 131880769929031, 96891952448950 | "Water Footstep 1-3" | MaxedPerfection | Audio (free) | `FOOTSTEPS.Sets.Water` | n/a |
| Audio 15675059323 | "Roblox_UI_Bright_Click" | Roblox | Audio (free) | `AUDIO_SFX.UiClick` (every button) | n/a |
| Audio 139719503904449 | "UI_3_Clicks_02_Hover" | CoreCraft Studio | Audio (free) | `AUDIO_SFX.UiHover` (mouse-over) | n/a |
- 2026-12-10 A-AI: Creator Store decal 48786857 "Compass-icon" by franch112 (free), shown via rbxthumb on the Classes button (Icons.Compass).
- 2026-12-10 A-AI, Studio AI generate_mesh (explicit parts body / left wing / right wing), sky birds (Config.BIRD_LOOKS), replacing the duller ones:
  - Gull (8000 tris): "Bright stylized cartoon seagull in flight, wings spread wide ... white and soft blue-grey feathers and crisp black wing tips ... glossy yellow beak with a red dot ..." (asset 136341286977400)
  - Cormorant (8000): "Bright stylized cartoon cormorant ... glossy teal-green and black layered feathers ... orange-yellow hooked beak ..." (asset 87754826797057)
  - Pelican (9000): "Bright stylized cartoon brown pelican flying, both wings stretched straight out ... caramel brown and cream ... long orange-yellow bill with a pouch ..." (asset 125439928984614; a first try with a literal crown was dropped)
- 2026-12-10 A-AI: Creator Store model 122845179554687 "Realistic Animated Bird" by AnthonyPixel2886 (free): only its skinned hawk mesh 5355675841 + texture 5355675854 are used, loaded by id in shared/BirdRig with its 19 bones rebuilt in code (its scripts and animation are not used; safety-checked in a local Baseplate: one Script that plays an animation, Quenty's LightConfig helpers, no require(id)/loadstring/HttpService). Sky birds + the wake-up gull. Studio AI could not repaint it ("no permission to export"), so the gull is plain white and the others are tinted.
- 2026-12-10 A-AI: Creator Store decal 82270605307346 "gamepad icon" by xNoraStudio (free, white controller): the 🎮 Controls button picture (Icons.IMAGES.Controller, shown by its thumbnail).
- 2026-12-11 A-AI sound pass (brother A "send them to the game"): Roblox's own licensed audio only (creators Roblox, ProSoundEffects, APMOfficial; every id loaded and played in Studio; names, ids and volumes in Config AUDIO_MUSIC / AUDIO_AMBIENCE / AUDIO_SFX).
  - Music (APM): Breezy Hawaii 1848260695 (lobby), Island Dawn 1839848880 + Calm Seas 1835287276 + Along The Shoreline 1836052528 (day playlist), Oceans Of Calm 1845456667 (night), Low Drone 27 1843756318 (raid night), Drums of Battle 9047425352 (raid fight), Sea Monster 9043110758 (boss), Deep Ocean 1844643643 (underwater), Victory Fanfare 60 1836490797 (after the win).
  - Stings (APM): Goodnight Mr Uke 1841186475 (nightfall), Breezy Hawaii Tag2 1848272088 (day survived), Trip to the Coast sting 9038308445 (raid beaten), Fade Into Black 9042970982 (down), Victory Fanfare Sting 1836473422 (win).
  - Ambience (PSE): Water Lap Small Waves 9120572331, Seagulls 2 9112870701, Seagulls 1 9112870623, Eerie Gusts 9113732046, Desert Wind Light Gusts 9114057128 (replaces the non-partner wind 551546110), Water Lap Active 9120570661, Dock Creak 9117340096, Heavy Rain 9112794265, Heavy Surf 9126201834.
  - Effects (Roblox UI pack): Small Click 15675032796, Hover 10066931761/10066936758/10066942189, Whoosh 15675024286/15675012262, Back 10066914500, Cute Pop 15675055424, Purchase 10066947742, Delete 15675075163.
  - Effects (PSE): dive splashes 9120585530/9120585252, hammer 9114756916/9114756004/9114755635/9114756724, board drop 9113466920, coins 9113849731/9113849583, desk bell 9114059123, body hit 9113502506, swooshes 9119738197/9119738827/9119739198/9119741246/9119741493, hurt 9120417141/9120417632/9120416464/9120417581, apple chew 9113138415, gulps 9114172109/9114172114/9114171960/9114171955, splash 9119479417, bubbles 9120312969, reel 9114451733/9114449412/9114451555, water burst 9126173160, fish flop 9114447546/9114447775/9114447579, magic glows 9116394545/9116394876/9116395089, seagull squawks 9118858279/9118858265/9118858259, creaks 9120839010/9120839174, handsaw 9114769979/9114770237, ratchet 9116785204, lightning crack 9126069838, distant thunder 9120018411, hand bell 9113584742, ship horn 9119077419, log drop 9120871244, fire whoosh 9114446852, wood chops 9120807060/9120808413/9126236679/9126237063.
  - Dropped: Footsteps Sand 9083846829 (not a Roblox partner), Alarm Buzzer 9113085663 (too harsh for kids).

## 2026-12-11 (A-AI) Iggy Rex, the day 100 boss (Studio AI, generate_mesh)
| Mesh 79892674312380 / 83088257652884 / 76611509115039 / 120213911749654, textures 121561596110501 / 116201671948317 / 101448464558009 / 96973126154917 | Iggy Rex body / head / crab claw / tail (Studio AI `generate_mesh`, 18000 tris, explicit parts; prompt "Friendly cartoon giant iguana character standing on two legs, bright green scales, big round yellow eyes, orange construction hard hat on its head, orange safety vest, bushy moustache, one big red crab claw as its right hand, orange shell plates on its back, orange throat flap, long green tail, chunky stylized toy look, bright colors") | Studio AI (this account) | Mesh | `Map.Act1.WaterTower.Iggy` (x1.2) | No scripts (generated) |
| Mesh 120580252576351, texture 118159003816913 | Sunny Bay water tower (Studio AI `generate_mesh`, 8000 tris; prompt "Classic small-town water tower, round light blue tank with a cone roof on four tall white steel legs with cross braces, a round walkway with a railing around the tank, ladder up one leg, bright cheerful stylized game look, clean and chunky") | Studio AI (this account) | Mesh | `Map.Act1.WaterTower.Tower` (x1.3) | No scripts (generated) |

## 2026-12-11 (A-AI) Enemy polish pass (Studio AI, generate_mesh; user: "better graphics on enemies", "see weapons in hand")
| Mesh 138541819134857, texture 101293606323341 | Iguana (8000 tris; prompt "Cute but menacing cartoon green iguana lizard, chunky stylized toy look, bright lime green scales with teal stripes, orange spiky crest down its back, big friendly yellow eyes, wide grin, four short legs, long striped tail..."). Config.IGUANA_MESH |
| Mesh 91798933238555, texture 92114411594072 | Glowjaw body segment (2000 tris; prompt "A plain smooth egg-shaped capsule, navy blue on top and pale blue underneath, a row of small glowing cyan dots along each side, one small blue triangle fin on top, no face..."). Config.NIGHT_HUNTER_BODY |
| Mesh 139764452369090, texture 75419341006534 | Crowbar weapon (2500 tris; prompt "A single long straight metal crowbar, a thin hexagonal dark steel rod, one end bent into a curved J hook with a split nail-pulling claw, the other end a flat wedge tip, red paint..."). Config.GEAR_WEAPONS |
| Mesh 116093166637702, texture 93949861329304 | Soggy's oar (2500 tris; prompt "A single broken wooden boat oar lying alone ... flat paddle blade painted faded blue, isolated object"). Config.MUTANTS.Weapons.Oar |
| Mesh 127783152789142, texture 98368617107126 | Barnacle Soggy's rusty pipe (2500 tris; prompt "Rusty bent metal water pipe club with a pipe elbow joint at the top end, orange rust spots and white barnacles"). Config.MUTANTS.Weapons.Pipe |
| Mesh 134044614980428, texture 99348467451943 | Brute Soggy's anchor (3000 tris; prompt "Small heavy iron ship anchor held as a club, dark iron with green algae and white barnacles, a short frayed rope"). Config.MUTANTS.Weapons.Anchor |
- Dropped tries: a crowbar that came out as a hammer, an oar held by a little wooden man, an eel segment that came out as a whole fish.

- 103081816845736 | "Headphones Icon" (white headphones decal) | Ma1lo037 | Creator Store, free | the "Best with headphones" notice (Icons.IMAGES.Headphones) | 2026-12-11 A-AI
- Studio AI 2026-12-11 (A-AI, far places, tools/build-farplaces.luau): shrimp trawler 74202051182239 (tex 129685429846045) "Stylized cartoon Gulf coast shrimp trawler boat, white wooden hull with a red stripe, small white wheelhouse ... outrigger booms with green shrimp nets"; delivery truck 129680193242372 (tex 98675348939396) "white box delivery truck with a blue stripe and a big blue water drop logo ... stacked yellow water pumps"; derrick 134899893311356 (tex 120896231948513) "oil drilling derrick tower only, tall tapered red and white steel lattice tower"; car 79631677986038 (tex 96772704213598) "small family hatchback car, bright sky blue paint, round chunky toy-like shapes". Dropped: the opening movie's whole-rig mesh on the deck (a rig on a rig).
- Studio AI 2026-12-11 (A-AI) class characters: 20 generate_avatar (npc) avatars, prompts in docs/research/class-avatar-prompts.md, mesh/texture ids in src/shared/Rigs/ClassRigs.luau; shop pedestals and the class picker.
- Studio AI 2026-12-11 (A-AI) boats (generate_mesh, 10000 tris, one piece): skiff 107383977808026 "a chunky cartoon Florida fishing skiff boat, glossy white fiberglass hull with a bold red stripe ..."; jet ski 104955721275753 "a chunky cartoon jet ski personal watercraft, glossy bright yellow body with blue racing stripes ..."; airboat 105404128342106 "a chunky cartoon swamp airboat ... big round orange fan guard ... facing straight backward" (Yaw 180). Tag BoatLook in Map.Act1.Vehicles, BoatService.
- Studio AI 2026-12-11 (A-AI) driving animation 89696119956746 (generate_animation, 3 s loop: "a person sits on a low seat with knees bent forward, holds a boat steering handlebar ..."), Config BOAT_DRIVE_ANIM.
- 2026-12-11 (A-AI, drawn with PIL, tools/waterfx/make.py) water pictures: droplet 96442731133241 (flying water bit), lens drop 106346832479202 and lens drip 86011286871790 (drops on the screen); WaterFx.luau.
- Studio upload (ours): splash ring rbxassetid://137578003321407, wake foam rbxassetid://81255514047351 (tools/waterfx/make2.py) — WaterFx foam ring, boat wake. Class characters Pirate, Ninja, Vampire, Robot: Studio AI generate_avatar, in src/shared/Rigs/ClassRigs.luau.

- Own pictures (tools/waterfx/make3.py, numpy+PIL, 2026-12-12): Spray 127195701919732 (water beads 2x2), Sheet 80505156949289 (splash crown 2x2), LensDrop 121009842178470 (screen bead), LensTrail 111665284015591 (wet streak). Used in WaterLook.luau / WaterFx.luau.
- Own picture Mist 81673879298594 (tools/waterfx/make_mist.py: a thin haze of fine droplets, 2x2), boat mist and jet ski jet haze.
| Fish mesh: Pompano (orange/white stripes) | Studio AI generate_mesh (body + tail fin parts), 2026-12-12 | FishLook.luau MESHES (fish schools, catch card, fish in hand) | prompt: "a stylized bright orange and white striped reef fish ..." |
| Fish mesh: Mahi (blue/yellow tang) | Studio AI generate_mesh (body + tail fin parts), 2026-12-12 | FishLook.luau MESHES (fish schools, catch card, fish in hand) | prompt: "a stylized bright blue and yellow tang fish, flat oval body ..." |
| Fish mesh: Sardine (silver/teal) | Studio AI generate_mesh (body + tail fin parts), 2026-12-12 | FishLook.luau MESHES (fish schools, catch card, fish in hand) | prompt: "a stylized silver and teal sardine fish, slim streamlined body ..." |
| Fish mesh: Snapper (red) | Studio AI generate_mesh (body + tail fin parts), 2026-12-12 | FishLook.luau MESHES (fish schools, catch card, fish in hand) | prompt: "a stylized bright red snapper fish, side view classic fish shape, pointed snout, forked tail fin ..." |

## 2026-12-12 (A-AI) Jointed creatures (Studio AI generate_mesh, explicit parts; ids in src/shared/Rigs/CreatureParts.luau)
| Dog | Studio AI generate_mesh, separate pieces for joints | CreatureParts.luau (JointRig); stray and tame dogs on every client (AnimalRigs.client, over DogService's hit box) | prompt: "friendly cartoon stray dog standing on four legs, scruffy tan and white fur, floppy ears ... (body, head, 4 legs, tail)" |
| Crab (Snapper) | Studio AI generate_mesh, separate pieces for joints | CreatureParts.luau (JointRig) | prompt: "cute cartoon crab with a few small teal coral bumps ... (shell, 2 claws, left/right legs)" |
| Clawster | Studio AI generate_mesh, separate pieces for joints | CreatureParts.luau (JointRig) | prompt: "cartoon crab with one huge claw and one small claw ..." |
| Tank Crab | Studio AI generate_mesh, separate pieces for joints | CreatureParts.luau (JointRig) | prompt: "gigantic chunky cartoon king crab covered in a thick teal coral shell ..." |
| Bandit coon | Studio AI generate_mesh, separate pieces for joints | CreatureParts.luau (JointRig) | prompt: "cartoon raccoon bandit on four legs ..." |
| Coral Coon | Studio AI generate_mesh, separate pieces for joints | CreatureParts.luau (JointRig) | prompt: "cartoon raccoon on four legs with teal coral growing along its back ..." |
| Brute Coon | Studio AI generate_mesh, separate pieces for joints | CreatureParts.luau (JointRig) | prompt: "big chunky cartoon raccoon brute standing tall on two legs like a wrestler ..." |
| Gator | Studio AI generate_mesh, separate pieces for joints | CreatureParts.luau (JointRig); the water gator on every client (AnimalRigs.client, over GatorLook's hit box, stretched long and low by CREATURE_RIGS.GatorStretch) | prompt: "long low cartoon alligator standing on four short legs ... (body, head, jaw, 4 legs, tail)" |
| Deepling | Studio AI generate_mesh, separate pieces for joints | CreatureParts.luau (JointRig) | prompt: "small cute kawaii alien creature standing on two short legs ..." |
| Deep Warrior | Studio AI generate_mesh, separate pieces for joints | CreatureParts.luau (JointRig) | prompt: "cute kawaii alien warrior standing on two legs ..." |
| Deep Brute | Studio AI generate_mesh, separate pieces for joints | CreatureParts.luau (JointRig) | prompt: "big chunky kawaii alien brute standing on two thick legs ..." |
| Shellback boss (jointed) | Studio AI generate_mesh, separate pieces | CreatureParts.luau | prompt: "big friendly cartoon crab, wide oval orange shell with a few barnacles, one large claw and one small claw, two round yellow eyes on stalks ..." |
| Iggy Rex (jointed) | Studio AI generate_mesh, separate pieces | CreatureParts.luau | prompt: "friendly cartoon giant iguana character standing on two legs, ... orange construction hard hat, orange safety vest, one arm ends in a big red crab claw ..." |
| Glowjaw head (jointed) | Studio AI generate_mesh, separate pieces | CreatureParts.luau | prompt: "cartoon anglerfish head, bright blue round head, big round yellow eyes, ... antenna ... glowing yellow light bulb ..." |
| Deep Lights UFO (jointed) | Studio AI generate_mesh, separate pieces | CreatureParts.luau | prompt: "cute cartoon flying saucer UFO, shiny silver and teal hull, clear glass dome, ring of round colorful lights, hatch underneath ..." |
| Old Toot (jointed) | Studio AI generate_mesh, separate pieces | CreatureParts.luau | prompt: "friendly cartoon tugboat character with a face, red and white hull with black tire bumpers ..." |
| Neon jellyfish (jointed) | Studio AI generate_mesh, separate pieces | CreatureParts.luau | prompt: "giant cute cartoon jellyfish, round glowing pink and cyan bell dome with big friendly eyes ..." |

## 2026-12-11 (A-AI) Fight sound pass (brother A: "fights first ... better sfx")
Every id loaded in Studio (Sound.IsLoaded, TimeLength read) before use. Pro Sound Effects and APM Music are licensed by
Roblox for every game; the "Roblox" ones are Roblox's own UI pack. Played by `FightSfx.Cue` (FightSounds.client, Weapon.client, HitMarkers.client).

| Asset id | Name | Creator | Type | Used where | Checked |
|---|---|---|---|---|---|
| Audio 9120413351, 9120415601 | "Video Game Effects 9 / 12" (fight kicks and punches, 0.85 / 0.98 s) | ProSoundEffects | Audio (free) | `AUDIO_SFX.HitFlesh` (hit lands on a Soggy, raccoon, Deepling, dog, Glowjaw, iguana) | loads |
| Audio 9113502495 | "Body Hits 7" (1.27 s) | ProSoundEffects | Audio (free) | `AUDIO_SFX.HitFlesh` (3rd take) | loads |
| Audio 9120490790, 9120490666 | "Walnuts Crunch Shell Crack Break 7 / 5" | ProSoundEffects | Audio (free) | `AUDIO_SFX.HitShell` (crabs), `Bite` and `GlowjawBite` (pitched) | loads |
| Audio 9120888980, 9120888847, 9120888730 | "Wood Hits Board Impacts On Fence Post 7 / 5 / 3" | ProSoundEffects | Audio (free) | `AUDIO_SFX.HitWood` (mimic crates) | loads |
| Audio 9118269934, 9125819216 | "Robot Impact Hollow Metal Hits Golf Club 3", "Robot Impact Miscellaneous Metal Clangs Clunks 4" (comic) | ProSoundEffects | Audio (free) | `AUDIO_SFX.HitMetal` (bosses, Big Sal) | loads |
| Audio 9113225986, 9113225734 | "Axe Impact Giant Thuddy Hits On Wood Floor 5 / 2" | ProSoundEffects | Audio (free) | `AUDIO_SFX.HitFinisher` (3rd combo smash), `BossSlam` (deep) | loads |
| Audio 9113525391 | "Body Impact 1" (big slams) | ProSoundEffects | Audio (free) | `AUDIO_SFX.KnockDown`, `BossSlam` (2nd take) | loads |
| Audio 84561671025592 | "Fun Adventure - Hit2" | APMOfficial | Audio (free) | `AUDIO_SFX.HitCrit` (a big hit number) | loads |
| Audio 15675028888, 15674975792 | "Roblox_UI_Whoosh_02 / 03" | Roblox | Audio (free) | `AUDIO_SFX.Dodge` (Dodging attribute) | loads |
| Audio 15675085146 | "Roblox_UI_Indicator" | Roblox | Audio (free) | `AUDIO_SFX.TellWarn` (enemy wind-up, cut to 0.7 s) | loads |
| Audio 15675043410 | "Roblox_UI_Tonal_Stinger" | Roblox | Audio (free) | `AUDIO_SFX.WeakSpotOpen` (fuse / valve glows) | loads |
| Audio 9125640290, 9116405618, 9125641003 | "Magic Poofs Short Breathy Bursts" (Stings) | ProSoundEffects | Audio (free) | `AUDIO_SFX.EnemyPoof` (enemy beaten) | loads |
| Audio 9118862367 | "Seahorse Whine 10" (Cartoon) | ProSoundEffects | Audio (free) | `AUDIO_SFX.DogYelp` (pitched up) | loads |
| Audio 9125467848, 9125475729 | "Creature Growls Lion Deep Guttural Rumbling 3", "Creature Vocal Spider Growl Belch Hiss Snarl 3" | ProSoundEffects | Audio (free) | `AUDIO_SFX.GlowjawGrowl` | loads |
| Audio 9113980319 | "Creature Mix Giant Crab Monster Roar Growl 1" (cut to 2.4 s) | ProSoundEffects | Audio (free) | `AUDIO_SFX.BossRoar` | loads |
| Audio 1846902530 | "Drama Sting 10" (brass stabs) | APMOfficial | Audio (free) | `AUDIO_SFX.BossPhase` (Music group) | loads |
| Audio 1836473422 | "Victory Fanfare Sting" (already `Win`) | APMOfficial | Audio (free) | `AUDIO_SFX.BossBeaten` (Music group) | loads |
| Audio 9119738197, 9119738827, 9119739198, 9119741246, 9119741493 (reused) | PSE "Swoosh Pack High End" (already `Swing`) | ProSoundEffects | Audio (free) | `AUDIO_SFX.SwingLight` / `SwingHeavy` (pitched by weapon) | loads |
| Audio 9113957586, 106265129561095, 95722591785076 (reused) | crab claw clicks, small squeak, snake hiss (listed above) | see above | Audio | `AUDIO_SFX.ClawSnap`, `DeeplingSqueak`, `GatorHiss` (pitched) | loads |

## 2026-12-11 (A-AI) Enemy moves for person-shaped mutants (Studio AI generate_animation, default R15 rig; ids in Config.MUTANTS.Anims)
| Clip | Id | Where | Prompt |
|---|---|---|---|
| Walk (in place) | 98849210805616 | MutantService (all Soggy stages) | "a soggy zombie walks in place on the spot without moving forward, slow heavy shambling steps, both arms stretched forward, dragging its feet, head tilted, seamless walk cycle loop" (2 s) |
| Idle | 117737372631068 | MutantService | "a goofy zombie stands in place swaying slowly side to side, then scratches its head with the right hand, lowers the hand and keeps swaying, ends in the same pose it started" |
| WindUp | 115435646264576 | MutantService (red Tell) | "a zombie stands in place and winds up for an attack: pulls the right arm far back behind the shoulder and leans the upper body back, holding the pose, exaggerated and cartoony" (1 s) |
| Swipe | 85602607946534 | MutantService (default strike) | "a zombie lunges one step forward and swipes the right arm across in front of its body in a big fast claw swipe, then steps back to where it started, cartoony and readable" (1.5 s) |
| Swing | 88197637474687 | MutantService (Soggy with Oar, Barnacle with Pipe) | "a zombie holding a club in the right hand stands in place, raises the right arm up over the right shoulder, then swings it down and across diagonally in a big strong overhead swing, follows through, then returns to standing" (1.5 s) |
| Smash | 97514727162085 | MutantService (Brute with Anchor) | "a big heavy brute stands in place, raises both arms high above its head with hands together, then smashes both arms down hard in front of it, bending forward, then straightens up, heavy and powerful" (2 s) |
| Flinch | 116912545124373 | MutantService (hit) | "a person gets hit in the chest and flinches, staggering one short step backward with arms up, then recovers to standing, quick" (1 s) |
| Dizzy | 87025775644819 | MutantService (Beaten) | "a dizzy cartoon zombie wobbles in place, staggers in a small circle, then plops down to sit on the ground and stays sitting, swaying its head dizzily, ends sitting" |
| Taunt | 113649548553984 | MutantService (Idle) | "a cheeky zombie stands in place and taunts: beckons twice with the right hand toward itself as if saying come here, bobbing its head, then lowers the hand, playful" |
| (unused) walk with root motion | 74275435997119 | none: walked 8 studs forward inside the clip; replaced by the in-place walk | "a soggy zombie walks forward slowly ... both arms stretched forward ..." |
| (unused) long swipe / smash / swing | 128765742910537, 99767559545214, 126836011650700 | none: 6-12 s long; regenerated at 1.5-2 s | same prompts without a length |
## 2026-12-12 (A-AI) Building detail kit (Studio AI generate_mesh / generate_material; ids in Config.BUILDING_DRESS.Meshes and the project files)
Blender was not used: Open Cloud asset upload is not granted, so a Blender file can't be uploaded; all of these are Studio AI.
Drawn as Parts with a SpecialMesh (BuildingDressKit.luau), cloned from a pool near the camera only.
| AC unit (mesh 126666273961202, tex 75726069808382) | Studio AI generate_mesh, 3000 tris max | roofs (Shop / Motel / Tall) | prompt: "stylized cartoon rooftop air conditioner unit, chunky metal box with round fan grille on top, pale grey with a little rust, bright fun style" |
| Water tank (mesh 132133555026500, tex 74451285386272) | Studio AI generate_mesh, 3000 tris max | NOT USED (review 2026-12-12: red body with green legs read as a teapot; id kept in Config for a better re-take) | prompt: "stylized cartoon rooftop water tank, round wooden barrel tank on four short metal legs with a cone lid, bright fun style" |
| Satellite dish (mesh 116933404937022, tex 126850278932299) | Studio AI generate_mesh, 2500 tris max | roofs; house walls under a sloped roof | prompt: "stylized cartoon satellite dish on a short pole mount, white dish, bright fun style" |
| Window frame (mesh 92862473066237, tex 86291505322058) | Studio AI generate_mesh, 2000 tris max | walls | prompt: "stylized cartoon house window, white painted wooden frame with cross bars and a small sill, dark glass panes, flat, bright fun style" |
| Boarded window (mesh 72570392031637, tex 132738667622029) | Studio AI generate_mesh, 2000 tris max | walls (over a dark backing block) | prompt: "stylized cartoon boarded up window, three crooked wooden planks nailed in an X and across, plywood brown, flat, bright fun style" |
| Laundry rack (mesh 100969205339488, tex 135776309440920) | Studio AI generate_mesh, 3000 tris max | flat roofs (House / Motel) | prompt: "stylized cartoon laundry line, a sagging rope with colorful shirts, towels and socks hanging with clothespins, bright fun style" (came out as a line on two posts, so it stands on roofs; lines between buildings are code-built) |
| Tire (mesh 108120585507151, tex 134085757070164) | Studio AI generate_mesh, 2000 tris max | hung on a wall above the waterline | prompt: "stylized cartoon old car tire, chunky black rubber with tread, a little worn, bright fun style" |
| Driftwood (mesh 117823316248609, tex 96446593027693) | Studio AI generate_mesh, 2000 tris max | caught against a wall at the waterline | prompt: "stylized cartoon driftwood log, sun-bleached pale grey wood branch with a few stubby broken branches, bright fun style" (came out as an upright stump: stretched and laid on its side) |
| BD_WhiteStucco MaterialVariant (Plaster; color 95132382761780, normal 101052484311466, rough 115480203260982, metal 98785654214758) | Studio AI generate_material (option 3 of 4) | big plain walls of shops / motels / tall buildings (not break-in buildings) | prompt: "bright pure white smooth stucco wall, almost white, very light, with faint fine hairline cracks and soft bumps, no dirt, no stains" |
| BD_WhiteSiding MaterialVariant (WoodPlanks; color 103650108702169, normal 89909172332945, rough 105465539353995, metal 111579382740821) | Studio AI generate_material (option 3 of 4) | big plain walls of houses / shacks | prompt: "bright white painted horizontal wooden clapboard siding, almost white, very light, clean, faint plank lines" |
Tried and not used: a striped shop awning (came out as a stand on legs, then a market stall; awnings are code-built wedges instead) and "weathered stucco" / "painted siding" materials (their dark colour maps turned the bright walls grey; the near-white ones keep the wall colour).
| Sunken bungalow: mesh 109324980492066, texture 129554535527355 | Studio AI generate_mesh, 6000 tris, no segmentation | SunkenTownView.client (Config.SUNKEN_HOUSE_LOOK.Kinds) | prompt: "stylized flooded pastel beach bungalow, one storey, wooden siding, gable roof, front door in the center of the front wall, two windows with broken glass, barnacles and green algae covering the lower half, bright cartoon colors, chunky shapes, game asset" |
| Sunken raised stilt house: mesh 71071159605840, texture 133466786837360 | Studio AI generate_mesh, 7000 tris | SunkenTownView.client | prompt: "wide rectangular raised beach house on many short wooden pilings, Gulf coast stilt house, long front porch with railing, wide front stairs, flat wide body with a low hip roof, peeling pastel paint, broken windows, algae on the pilings, bright stylized cartoon, chunky shapes, game asset" (first try 126207156237117 came out a narrow A-frame birdhouse: dropped) |
| Sunken corner shop: mesh 75994006328178, texture 90461590342776 | Studio AI generate_mesh, 6000 tris | SunkenTownView.client | prompt: "stylized flooded small corner shop building, one storey, flat roof, striped fabric awning over a wide shop window and a front door in the center, broken glass, barnacles and green algae on the lower half, bright cartoon colors, chunky shapes, no text, no signs, game asset" (no door came out: you swim in through the broken shop window) |
| Sunken two-storey with balcony: mesh 118827313794802, texture 132502195914679 | Studio AI generate_mesh, 7000 tris | SunkenTownView.client | prompt: "stylized flooded two storey beach house with a wooden balcony on the upper floor, front door in the center, broken windows, shutters, barnacles and green algae on the lower half, pastel paint, bright cartoon colors, chunky shapes, game asset" |
| Floating roof tip: mesh 93832565580284, texture 137496504573332 | Studio AI generate_mesh, 3000 tris | SunkenTownView.client (Config.SUNKEN_HOUSE_LOOK.Roof) | prompt: "thin flat broken piece of a sloped house roof, a single flat panel of red roof shingles with a jagged broken edge, like a raft, very flat and thin, bright stylized cartoon, chunky, game asset" (came out a small tiled A-frame: used as a roof tip poking out of the sea; first try 90259563418347 was a box, dropped) |
| Kelp clump: mesh 123569473851684, texture 103916131299326 | Studio AI generate_mesh, 2000 tris | SunkenTownView.client (Config.SUNKEN_HOUSE_LOOK.Kelp) | prompt: "clump of tall wavy green kelp seaweed strands growing from a small rock, bright stylized cartoon, soft rounded shapes, game asset" |
## 2026-12-11 (A-AI) Blender quadrupeds with real bones (branch a/blender-quad)
Made in Blender 5.3 by headless scripts (art/blender/scripts/quad/), one skinned mesh + armature each, one painted
colour-atlas PNG. Bones and roles: art/blender/<Name>.json. Posed in game by src/client/BoneRig.luau (not wired yet).
Upload files in C:/Users/glory/Documents/SunnyBayUploads (FBX has the PNG embedded too).
Exported with Roblox's Blender guide settings (Forward Z, Up Y, Apply Scalings = FBX Unit Scale): in the 3D Importer
set World Forward = Front, World Up = Top, Scale Unit = Stud; the nose then faces Roblox -Z at the stud size below.

| Asset | Source | Files | Notes |
| --- | --- | --- | --- |
| Dog (stray mutt) | Blender (A-AI), not uploaded yet | Dog.fbx, Dog.png, art/blender/Dog.blend/.json | 8954 tris, 24 bones, ~4 studs long |
| Bandit (raccoon) | Blender (A-AI), not uploaded yet | Bandit.fbx, Bandit.png, art/blender/Bandit.blend/.json | 8528 tris, 25 bones, ~3 studs long (+tail) |
| Brute Coon | Blender (A-AI), not uploaded yet | BruteCoon.fbx, BruteCoon.png, art/blender/BruteCoon.blend/.json | 9384 tris, 25 bones, ~5 studs long, pail helmet, tyre pads, stop-sign plate |
| Gator | Blender (A-AI), not uploaded yet | Gator.fbx, Gator.png, art/blender/Gator.blend/.json | 9984 tris, 24 bones (Jaw, Tail1-5), ~14.4 studs long |
## 2026-12-11 (A-AI) Blender rigged models: crabs + Big Lid (Blender (A-AI), not uploaded yet)
Made in Blender 5.3 from scripts (`art/blender/build_crab_lid/`), real bones, one 512 px colour atlas each.
Upload files wait in `C:/Users/glory/Documents/SunnyBayUploads/` until asset upload is turned on. Bone lists: `art/blender/<Name>.json`.

| Name | Source | Files | Notes |
|---|---|---|---|
| Snapper (small crab, 3 studs) | Blender (A-AI), not uploaded yet | Snapper.fbx, Snapper.png, art/blender/Snapper.blend/.json | 1 skinned mesh, 7924 tris, 20 bones (6 legs x2, 2 claws upper+pincer, 2 eye stalks); grumpy brows |
| Shellback boss (70 studs wide) | Blender (A-AI), not uploaded yet | Shellback.fbx, Shellback.png, art/blender/Shellback.blend/.json | 2 skinned meshes (Shellback_Body 6636, Shellback_Limbs 4864 tris), 21 bones (+Mouth jaw); big right claw, barnacles, floodlight eyes |
| Big Lid (chest mimic, 12 studs tall) | Blender (A-AI), not uploaded yet | BigLid.fbx, BigLid.png, art/blender/BigLid.blend/.json | 1 skinned mesh 7798 tris + Keyhole mesh 268 tris skinned to Body (set Neon purple); 10 bones: Lid hinge (0-80 deg), Tongue1-3, 4 legs |
## 2026-12-11 (A-AI) Sea bosses made in Blender with real bones (Blender (A-AI), not uploaded yet)
Built headless in Blender 5.3 from code (lofted shapes, no outside assets). One 512 px colour atlas each, one material,
bones named in `art/blender/<Name>.json`. Upload files sit in `C:/Users/glory/Documents/SunnyBayUploads/` until
asset:write is on.
| Model | Made with | Files | Notes |
|---|---|---|---|
| Fin (pool shark boss) | Blender (A-AI), not uploaded yet | Fin.fbx, Fin.png; art/blender/Fin.blend, Fin.json | ~39 studs; 14 bones (Spine1-5 + Tail, Head, Jaw, Dorsal, Fin_L/R, Pupil_L/R); FinBody 5512 tris + Lifebuoy 768 (rigid on Spine2) |
| Glowjaw (night anglerfish) | Blender (A-AI), not uploaded yet | Glowjaw.fbx, Glowjaw.png; art/blender/Glowjaw.blend, Glowjaw.json | ~10-12 studs; 9 bones (Body, Jaw, Lure1-3, Fin_L/R, Tail); body 5764 tris + Bulb 440 (rigid on Lure3) |
| Neon (giant jellyfish boss) | Blender (A-AI), not uploaded yet | Neon.fbx, Neon.png; art/blender/Neon.blend, Neon.json | ~28 tall; 35 bones (BellRim, BellTop, Tentacle1..8_1..4); 9684 tris |
| Old Toot (tugboat mimic boss) | Blender (A-AI), not uploaded yet | OldToot.fbx, OldToot.png; art/blender/OldToot.blend, OldToot.json | ~45 hull (+rope); 11 bones (Hull, Jaw, Cabin, Smokestack, Rope1-6); body 9494 tris + Stack glow band 448 (rigid on Smokestack) |
| Saucer (Deep Lights UFO) | Blender (A-AI), not uploaded yet | Saucer.fbx, Saucer.png; art/blender/Saucer.blend, Saucer.json | ~22 wide; no bones; rigid meshes Hull, Rim, Dome, Hatch (origin = hinge), Light01-12 |
### Blender models (A-AI), not uploaded yet
Made in Blender 5.3 from scripts in `art/blender/` (re-run: `blender --background --factory-startup --python art/blender/<Name>_build.py -- <repo> <thumb dir>`).
Upload files wait in `C:/Users/glory/Documents/SunnyBayUploads/` until asset:write is on. FBX export matches Roblox's own Blender plugin (scale 0.01, -Z forward, Y up, texture embedded): 1 Blender unit = 1 stud. Bones and sizes: `art/blender/<Name>.json`.

| Model | Files | Tris / bones | Size (studs) | Status |
|---|---|---|---|---|
| Deepling (skinned, real bones) | `Deepling.fbx`, `Deepling.png` (calm), `Deepling_Angry.png` (purple + red eyes, same UVs); source `art/blender/Deepling.blend` | 8788 tris, 1 mesh, 21 bones (Hips…Jaw, arms, legs, Fin_L/R) | 3.0 × 4.7 × 2.0 | Blender (A-AI), not uploaded yet |
| Iggy Rex (skinned, real bones) | `IggyRex.fbx`, `IggyRex.png`; source `art/blender/IggyRex.blend` | 8880 body + 8850 limbs/tail/hard hat (hat 100% on Head), 2 meshes, 28 bones (Jaw, Tongue, Dewlap, Pincer_L, Tail1-6) | 19.5 × 30.1 × 37.9 | Blender (A-AI), not uploaded yet |

## Blender (A-AI), not uploaded yet
Made in Blender 5.3 by script (`art/blender/buildingkit_src/`), source `art/blender/BuildingKit.blend`, manifest
`art/blender/buildings.json` (size in studs, attach rule, waterline, tris), thumbnails `art/blender/thumbs/`. Upload files in
`C:/Users/glory/Documents/SunnyBayUploads/`: every FBX uses the one shared atlas `Bld_Kit.png` (1024 px). Rigid meshes, no bones.

| Files | Name | Tris | Size (studs, x·y·z) | Attach |
|---|---|---|---|---|
| Bld_WindowFrame.fbx | Window with frame, sill, shutters | 376 | 9.4·6.2·1.0 | wall |
| Bld_WindowBoarded.fbx | Boarded-up window | 364 | 5.8·6.2·1.0 | wall |
| Bld_Awning.fbx | Striped shop awning | 200 | 10·3.0·4.1 | wall |
| Bld_ACUnit.fbx | AC condenser | 228 | 3.8·3.3·4.6 | roof/ground |
| Bld_WaterTank.fbx | Rooftop water tank | 696 | 4.2·9.5·4.5 | roof |
| Bld_SatelliteDish.fbx | Satellite dish | 284 | 3.4·3.9·2.6 | roof |
| Bld_SolarPanel.fbx | Solar panel on stand | 144 | 6.2·2.2·3.8 | roof |
| Bld_Gutter.fbx | Gutter segment (8 long) | 144 | 8.1·0.9·1.1 | edge |
| Bld_LaundryLine.fbx | Laundry line with clothes | 528 | 10.4·6.4·2.0 | ground |
| Bld_Tire.fbx | Old tyre | 407 | 3.5·1.3·3.5 | ground/float |
| Bld_Driftwood.fbx | Driftwood log | 296 | 6.1·2.3·2.6 | ground/float |
| Bld_FloodStain.fbx | Flood waterline decal strip (PNG alpha) | 2 | 8·4·0 | wall |
| Bld_BeachHouseStilts.fbx | Beach house on stilts | 6896 | 22.5·27.3·34.8 | ground (waterline 5.05) |
| Bld_Bungalow.fbx | Pastel bungalow | 5052 | 26.9·21.4·22.6 | ground (waterline 4.5) |
| Bld_CornerShop.fbx | Corner shop with awning | 5119 | 28.3·21.7·25.4 | ground (waterline 4.5) |
| Bld_TwoStorey.fbx | Two-storey house with balcony | 7627 | 25.2·28.5·24.4 | ground (waterline 6.0) |
| Bld_FloatingRoof.fbx | Floating roof with clutter | 1190 | 15.1·8.9·12.2 | float (waterline 2.65) |
| Big Lid chest mimic (jointed: chest body, lid, tongue) | Studio AI generate_mesh, explicit pieces, 14000 tris (2026-12-11, A-AI) | CreatureParts.luau `BigLid`, BigLid.client | prompt: "friendly cartoon giant treasure chest monster, chunky toy style, warm brown painted wood planks with shiny gold corner bands and rivets, a big round gold keyhole plate on the front, lid open showing rows of rounded white blunt teeth and a purple glowing inside, a long fat pink cartoon tongue sticking out, bright colors, all ages, no gore, facing forward"; meshes 88006012187379 / 108854652818217 / 96581111039026 (package 90653440310765) |
| Fin the pool shark (jointed) | Studio AI generate_mesh, separate pieces (body, head, jaw, tail, dorsal fin, left fin, right fin), 12000 tris | CreatureParts.luau "Fin", Fin.client | prompt: "friendly cartoon shark toy, chunky rounded body, bright sky blue back and white belly, big happy smile, pink gill stripes on its side, stylized, bright colors, all ages, facing forward" (asset 96439368184074) |
| Flamingo pool float | Studio AI generate_mesh, one piece, 4000 tris; mesh 128464467033973, texture 70539935262516 | Config.FIN.FloatMesh, FinService (Fin's pool) | prompt: "giant pink inflatable flamingo pool float ring, glossy bright pink, cartoon toy style, chunky, all ages" (asset 78248220771184) |
| "Reveal the Sharks (sting)" | Creator Store audio 1837737867, APMOfficial (free) | Config.AUDIO_SFX.FinSting (Fin's fight starts) | music sting |
| Neon jellyfish pieces, reused small (bell + 2 tentacles) | Studio AI (already logged above, no new generation) | CreatureParts.Neon | used by SeaEventsService jelly bloom (debris item "Jelly", SpecialMesh FileMesh, scaled to a 2.6-stud bell) |
| Gull body + wings, reused (Config.BIRD_LOOKS.Gull) | Studio AI (already logged, no new generation) | Config.BIRD_LOOKS | used by SeaEvents.client gull flock (Gulls event), SpecialMesh FileMesh parts moved with BulkMoveTo |
| Radio static 14145843513 (santinoOX98), reused | Creator Store audio (already logged as CUTSCENE_SFX.Radio) | Config.AUDIO_SFX.RadioStatic | the raft radio in the Radio call event |
| Deep Lights saucer pieces, reused (hull, dome, rim, hatch) | Studio AI (already logged, no new generation) | CreatureParts.Saucer | SeaEventsMore.client Light flyover saucer (SpecialMesh FileMesh parts, BulkMoveTo, the rim spins) |
| Lawn flamingo + palm pot meshes, reused (Config.RAFT_DECOR) | Studio AI (already logged, no new generation) | Config.RAFT_DECOR | SeaEventsMoreService parade float (festival-size flamingo, two palms) |
| APM "Breezy Hawaii" 1848260695, reused | Creator Store audio (already logged as lobby music) | Config.EVENTS.ParadeFloat.Music | the parade float's speaker (client Sound) |
| Reused: mesh 122560026834133 / texture 103047826687415 (KitBoat), 135315832758646 / 77866218567668 (dinghy, Config.BOAT_LOOK), 122071241721029 / 99560809295538 (blue barrel), 91416495125237 / 136060734039313 (crate); sounds ShipHorn, Splash, Chest, Sparkle (Config.AUDIO_SFX) | Raider nest: the half-sunk boat, the raiders' tied boats, deck floats and the stolen heap; horn/splash/chest sounds. No new assets | (already logged above) | Mesh / Audio | RaiderNestService, RaiderNest.client | No scripts (already in the game) |
| Reused: Studio AI saucer pieces Rigs.CreatureParts.Saucer (hull 108947410382583, dome 128871123444044, rim 122376679521885, hatch 134251664355337, with their textures) and the AlienService saucer (Config.ALIENS.Mesh/Texture, cloned for the fall); Roblox built-in particle textures (smoke_main, sparkles_main); sounds Whoosh, Thunder, Splash, Clang, Sparkle, LevelUp, Chest, Pickup (Config.AUDIO_SFX) | Fallen Light crash sites (broken saucer, falling saucer), Big Sal's aid room, the stadium gate team room. Everything else is plain code-built parts. No new assets | (already logged above) | Mesh / Audio | AftermathService, Aftermath.client | No scripts |
| Neon jellyfish (jointed) | Studio AI generate_mesh, separate pieces | CreatureParts.luau (used by Neon.client: the boss, and its baby jellies = the bell + one arm at 0.42 size) | prompt: "giant cute cartoon jellyfish, round glowing pink and cyan bell dome with big friendly eyes ..." |
| Swim stroke (R15 anim 97647385058904) | Studio AI generate_animation | Config.SWIM.Anims.Stroke | prompt: "a person swims forward with a smooth breaststroke loop, body leaning forward, both arms sweeping out and back, legs kicking like a frog, stays in place, loops seamlessly" |
| Tread water (R15 anim 95417489154470) | Studio AI generate_animation | Config.SWIM.Anims.Tread | prompt: "a person treads water in place, upright, both arms slowly sculling side to side at waist height, legs gently pedaling, calm, stays in place, loops seamlessly" |
| Swim burst kick (R15 anim 82069703154719) | Studio AI generate_animation | Config.SWIM.Anims.Kick | prompt: "a swimmer does one fast powerful dolphin kick dash forward, arms stretched straight ahead together ..." (1 s) |
| Underwater jab (R15 anim 83225812580934) | Studio AI generate_animation | Config.SWIM.Anims.Jab | prompt: "a person floating upright does one quick strong forward jab with the right arm holding a club ..." (1 s) |
| Benny's banner seaplane (jointed: body, propeller) | Studio AI generate_mesh, explicit pieces, 7000 tris (2026-12-11, a/map-wide) | CreatureParts.luau `BannerPlane`; OuterRingService (Airstrip) | prompt: "small friendly cartoon banner-towing propeller airplane, bright yellow body with red stripes, chunky toy style, single front propeller ..." |
| Drive-in snack bar | Studio AI generate_mesh, 6000 tris (2026-12-11, a/map-wide) | CreatureParts.luau `SnackBar`; OuterRingService (DriveIn) | prompt: "retro 1950s drive-in snack bar kiosk with a giant red and white striped popcorn bucket on the roof, bright colors, chunky toy style" |
| 1950s convertible | Studio AI generate_mesh, 3000 tris (2026-12-11, a/map-wide) | CreatureParts.luau `DriveInCar`; OuterRingService (DriveIn, 4 half-sunk cars) | prompt: "retro 1950s convertible car, turquoise and white, rounded chunky toy style, stylized, bright" |
| WAVE 98.1 radio studio | Studio AI generate_mesh, 7000 tris (2026-12-11, a/map-wide) | CreatureParts.luau `RadioShack`; OuterRingService (RadioStation) | prompt: "small cheerful retro radio station building with a big round satellite dish on the flat roof and a neon ON AIR sign, teal and orange, chunky toy style" |
| Coast Guard lifeboat | Studio AI generate_mesh, 6000 tris (2026-12-11, a/map-wide) | CreatureParts.luau `Lifeboat`; OuterRingService (CoastGuard) | prompt: "coast guard rescue lifeboat, bright orange and white hull with a small cabin, chunky toy style, stylized, friendly" |

## 2026-12-12 (A-AI, a/blender-wire) Blender models uploaded (Blender, ours; Open Cloud, creator user 108805097)
All approved by moderation. Ids also in `Config.BLENDER_MODELS` (creatures) and `Config.BUILDING_DRESS.Meshes` (kit).
Loaded at runtime by `BlenderModels` (server) into ReplicatedStorage.BlenderModels; drawn by `BlenderSkin` (client).
Import notes: quads/crabs/Deepling/Iggy/Big Lid/Shellback came in at the right stud size with the texture; Fin, Neon,
Old Toot, Saucer, Glowjaw came in 100x too big (Fin/Neon/Old Toot/Saucer clamped at 2048 studs, uniformly) and with no
texture: the server scales them to `Width` and puts the uploaded Image on every mesh.

| Model | Model asset | Texture (Image) | Used in |
|---|---|---|---|
| Dog | 111029846864381 | 118112719138076 | JointRig `Dog` (stray dogs) |
| Bandit (raccoon) | 94478271534608 | 128513286123780 | JointRig `Coon`, `CoralCoon` |
| Brute Coon | 101063919426355 (name moderated to ####) | 110560942990523 | JointRig `BruteCoon` |
| Gator | 127849939921370 | 121632456070816 | JointRig `Gator` |
| Deepling | 88331500521169 | 139759269536198; angry 87456408326013 | JointRig `Deepling`, `DeepWarrior`, `DeepBrute` |
| Snapper | 133611071462889 | 103700775220125 | JointRig `Crab`, `Clawster`, `TankCrab` |
| Shellback | 121574721250604 | 74169723549422 | JointRig `Shellback` (BossRigs) |
| Iggy Rex | 134253468159857 | 109833601488939 | JointRig `Iggy` (BossRigs) |
| Glowjaw | 98418011617351 | 125365002420093 | JointRig `Glowjaw` (NightHunter) |
| Saucer | 115232574083938 | 97223218313660 | JointRig `Saucer` (BossRigs; no bones) |
| Fin | 137047240913430 | 94013217695711 | loaded, not drawn yet (Fin.client has its own look) |
| Neon | 134917659441394 | 122534790884508 | loaded, not drawn yet (Neon.client) |
| Old Toot | 97734142206390 | 127767157121225 | loaded, not drawn yet (RaiderNest) |
| Big Lid | 80113548141883 | 94023177225412 | loaded, not drawn yet (BigLid.client) |
| Kit texture Bld_Kit.png | - | 137487116627785 | BUILDING_DRESS.Meshes AC/Tank/Dish/Boarded/Laundry |
| Kit PBR (surfpbr.py BldKit, pbr-misc/v3, 2026-12-14) models AC/Tank/Dish/Boarded/Laundry | 133043457286670 / 97978726388009 / 96320887904023 / 93527830552319 / 105016261316799 | maps Color 126645269266464, Normal 120511519713517, Rough 140296728812176, Metal 72923257355444 | BUILDING_DRESS.Pbr + Looks/BldKit |
| Bld_ACUnit | 95778877988255 (mesh 89818971494129) | kit | BUILDING_DRESS.Meshes.AC |
| Bld_WaterTank | 97097571005859 (mesh 139030633662881) | kit | BUILDING_DRESS.Meshes.Tank |
| Bld_SatelliteDish | 112838795840600 (mesh 129011925065377) | kit | BUILDING_DRESS.Meshes.Dish |
| Bld_WindowBoarded | 90331119244645 (mesh 122025166678198) | kit | BUILDING_DRESS.Meshes.Boarded |
| Bld_LaundryLine | 82624222054771 (mesh 78185615585018) | kit | BUILDING_DRESS.Meshes.Laundry |
| Bld_WindowFrame | 114063969914158 (mesh 118581391927559) | kit | not used (wider frame than the kit's window slot) |
| Bld_Tire | 93200109717976 (mesh 126598788561744) | kit | not used (lies flat; the kit hangs an upright tire) |
| Bld_Driftwood | 112060870539978 (mesh 126128080235496) | kit | not used (a lying log; the kit turns an upright stump) |
Not uploaded: Bld_Awning, Bld_Gutter, Bld_SolarPanel, Bld_FloodStain, Bld_FloatingRoof and the 5 whole buildings (no slot in the kit yet).

## Shooters (2026-12-12, A-AI)
- Gun looks: built in code from plain parts (src/shared/GunLook.luau), no outside asset.
- Hold pose: rbxassetid://507768375, Roblox's own R15 "toolnone" animation (Config.GUNS.HoldAnim).
- Sounds: existing Config.AUDIO_SFX ids re-pitched (hammer tap, heavy whoosh, fire whoosh, splash, axe thud, UI click): GunNail / GunHarpoon / GunFlare / GunWater / GunPipe / GunEmpty.
- Flare sparks: rbxasset://textures/particles/sparkles_main.dds (built into Roblox).

## 2026-12-12 (A-AI, a/blender-2) Blender remakes: iguana, UFO, crate mimic (Blender, ours; Open Cloud, creator user 108805097)
Boss after a phone play: "a lot of low poly slop", lizards "have no limbs", UFOs "look very bad". Made in Blender 5.3 by
headless scripts, one colour atlas each, uploaded with `open_cloud_invoke` (models approved; textures were "Reviewing"
at upload, but each FBX carries its own embedded texture, which the importer used). Loaded by `BlenderModels`.
Shots (local, not in git): `C:/Users/glory/Documents/SunnyBayShots/blender-2/` (before_*.jpg, after_*.jpg).

| Model | Model asset | Texture (Image) | Source | Used in | Size / tris |
|---|---|---|---|---|---|
| Iguana (rigged: 24 bones, 4 legs with 5 clawed toes, Tail1-5, Jaw) | 93620938487083 | 110480476686613 (natural green v2, Retex; v1 lime 78255118326120) | `art/blender/scripts/quad/iguana.py` → `art/blender/Iguana.blend/.json` | IguanaSkin.client over every iguana (BLENDER_MODELS.Iguana, IGUANA_SKIN) | 7.4 studs long at import, drawn 6; 8270 tris |
| Saucer v2 (rigid: Hull, Rim, Light01-12, Dome, Pilot, Beacon, Hatch) | 97964189033817 | 89825566715034 | `art/blender/scripts/saucer2.py` → `art/blender/Saucer2.blend/.json` | SaucerLook.client over saucers and the mothership (BLENDER_MODELS.Saucer, SAUCER_LOOK) | 23.6 wide; 17372 tris |
| Crate mimic (rigged like Big Lid: Body, Lid, Tongue1-3, Leg_FL/FR/BL/BR) | 78696518433610 | 94405727135830 | `art/blender/build_crab_lid/cratemimic.py` → `art/blender/CrateMimic.blend/.json` | MimicSkin.client over revealed mimics/raiders (BLENDER_MODELS.CrateMimic, MIMIC_SKIN) | 4 tall; 6856 tris |
Replaced looks (still the fallback if a model fails to load): Studio AI iguana mesh 138541819134857, Studio AI saucer
mesh 127386463372025 (+ the old v1 Blender saucer 115232574083938, no longer drawn), Studio AI mimic crate 133596853348787.
## Mutations (A-AI 2026-12-12, branch a/mutations)
- Traffic cone: mesh 76473940697931, texture 123905350387616 (Studio AI `generate_mesh`, 3000 tris, one piece; prompt "bright orange traffic cone with two white reflective stripes, a few small barnacles and a strand of green seaweed on it, chunky stylized cartoon, bright colors, kid friendly") → Cone-Head Mimic (`Config.MUTATIONS.Meshes.Cone`).
- Reused (no new upload): Big Lid chest/lid/tongue pieces (every mimic's chest + Chest Crab), Snapper legs, Clawster claw, Neon bell and tentacles, Fin fins, Soggy barnacle crust, Big Sal's barnacle trash can.

## 2026-12-12 (A-AI, a/realism-1) Realism pass 1: believable dog (Blender, ours; Open Cloud, creator user 108805097)
Script: `art/blender/scripts/real/dog.py` on the shared pipeline `art/blender/scripts/real/rlib.py` (metaball blockout,
voxel high poly with fur flow displacement, decimated 5.5k-tri skinned low poly, Cycles CPU bakes). Manifest
`art/blender/DogReal.json`, source `art/blender/DogReal.blend`. Model 133095517367209 (Dog + Collar + CollarTag,
5,916 tris, 29 bones, 4 weights max); ColorMap 73107557767790 (512), NormalMap 110628430320721, RoughnessMap
133326985784887, used through `src/shared/Looks/Dog*.model.json`. Superseded: model 83838820503320, colour v1
103254705887617, normal 105756084921733, rough 109789605143934; the stylized dog 111029846864381 / 118112719138076.
Brothers may want to replace: the dog's fur look (art-needed).
Iguana (same pass): `art/blender/scripts/real/iguana.py` (green iguana from reference: tail 2/3 of length with rings,
sprawled legs with five toes, dorsal spines, cheek shield, dewlap, beaded scale normal map, blinking lids). Manifest
`art/blender/IguanaReal.json`, source `art/blender/IguanaReal.blend`. Model 135740008965932 (4,280 tris, 4 weights
max, same bone names as before); ColorMap 73150090037314, NormalMap 76964391835787, RoughnessMap 85490224223451 via
`src/shared/Looks/Iguana.model.json`. Superseded: 93620938487083 / 110480476686613.
Dog v4 (coordinator review "reads as a greyhound or deer"): a lab/pit-mix stray, legs ~45% of the height, deeper
chest, longer back, thicker legs and paws, neck forward and head level (a warp step in `dog.py`). Model
137852605826724; ColorMap 91865544861644, NormalMap 94023449231692, RoughnessMap 86876332230739. Superseded: v2
133095517367209 / 73107557767790 / 110628430320721 / 133326985784887, v3 101125754465270 / 114352087963030 /
77321814325610 / 123400743629898.
Gull (same pass): `art/blender/scripts/real/gull.py`, herring gull in flight (grey mantle, black tips with white
mirrors, white trailing edge, yellow bill with red spot, pink feet tucked), 2,418 tris, bones named like the old
Creator Store bird so `shared/BirdRig` flaps it. Model 95698561894858; ColorMap 116607004161960, NormalMap
132458883372102, RoughnessMap 124262669679685 (`src/shared/Looks/Gull.model.json`). Manifest `art/blender/GullReal.json`.
Mimic chest (same pass): `art/blender/scripts/real/mimic.py`, a weathered sea chest (grey-brown planks with grain
and grooves, wet dark bottom with algae, rusted iron straps, corners, hasp and rivets, blunt teeth, wet pink tongue),
3,776 tris in three pieces ChestBody 1,620 / ChestLid 1,656 (made shut, posed open by code) / ChestTongue 500, one
shared 1024 map set. Model 129478528532904; ColorMap 136275559182750, NormalMap 100636777655782, RoughnessMap
115184311505383 (`src/shared/Looks/MimicChest.model.json`). Manifest `art/blender/MimicChestReal.json`. Bake ~590 s.
Detail pass (a/realism-2, "push the detail harder"): `art/blender/scripts/real/rdetail.py` adds per-pixel procedural
detail to the bakes (wood grain, cracks, wet rot; rust pitting; tongue papillae; fur strands and clumps; scales; feather
edges). Mimic v2: model 127386236406335; ColorMap 133960954791967, NormalMap 89028149024758, RoughnessMap
138217087657507 (1024); 512 set 98561286291981 / 140384434298051 / 73203806513165. Dog v5 (adds the DogFur alpha
cards, 144 tris): model 88851020610243; ColorMap 71710718675937, NormalMap 83644868319433, RoughnessMap
97693590544996 (1024); 512 set 78579291692362 / 127363797725611 / 134087693541231.

Realism pass 3 (a/realism-3): gull v2 model 124941934228025, 512 maps colour 110813835313127 / normal 81543018161704 / rough 117233353323498 (layered feather barbs, notched wing tips; art/blender/scripts/real/gull.py, 2898 tris). Iguana v2 model 114366818391649, 1024 maps colour 122289665191269 / normal 82165331035612 / rough 77125196805259 (big head/back scales, fine belly scales, neck/joint folds, grime in creases, Dewlap bone; iguana.py, 4280 tris). Made by us in Blender (no outside assets), uploaded via Open Cloud, Approved.
Dog v6 (a/realism-3, softer lighter under-tail tufts): model 118388327042399, 1024 maps colour 84491414886872 / normal 91900475439731 / rough 78557204432383 (rough was still "Reviewing" at upload; the rest Approved).
Realism pass 4 (a/realism-4), all made by us in Blender, uploaded via Open Cloud, Approved:
- Crab (shared Snapper look for Crab, Clawster, TankCrab; Gulf blue crab, art/blender/scripts/real/crab.py, 4512 tris + 854-tri barnacle/algae crust shown only on Clawster and TankCrab): model 127099072195088, 1024 maps colour 111983713150570 / normal 90651527759618 / rough 129131907742961.
- Gull v3 (feather rows of different lengths, soft grey-to-white, no stripe; gull.py + rdetail `_feathers`, 2898 tris): model 76543344908410, 512 maps colour 77467697437084 / normal 95006347379457 / rough 124540138128325 (rough was "Reviewing" at upload).
- Dog v8 (fur tufts drawn as pointed strand clumps that fade to clear at every edge, no square cards; dog.py, 5996 tris): model 118692703876051, 1024 maps colour 129132504148043 / normal 93357680372754 / rough 103105585172353.
Realism pass 5 (a/realism-5), all made by us in Blender, uploaded via Open Cloud, Approved unless noted:
- Crab v3 (claws 20% smaller with knuckles and inner-edge teeth, small glossy brown eyes; crab.py, 5186 + 854 crust tris): model 86505768612181, 1024 maps colour 134254100488878 / normal 99870006635026 / rough 111047632667800.
- Raccoon "Bandit" (grizzled fur, black mask, ringed tail, hand-like paws, alpha fur cards; coon.py, 5136 + 160 fur tris): model 95266123112952, maps colour 106387766848381 / normal 82564737279854 / rough 80060980800523. (First upload 101489930970419 / 105779914724474 replaced: too warm and blotchy.)
- Gator (keeled back plates, pale belly grid, upper teeth outside the jaw; gator.py, 8306 tris): model 125037488417338, maps colour 93447404259672 (graded by gator_grade.py) / normal 108685606850548 / rough 85405555842214 (graded; "Reviewing" at upload). Ungraded maps 80731219358172 / 100272332796284 unused.
- Deepling (same silhouette, wet mottled skin, needle teeth, finned ears; deepling.py, 7926 tris): model 100038625483917, maps calm colour 87769988683005, angry colour 95945186959401, normal 111088177321405, rough 91661798026379.
- Soggy sargassum clump (alpha cards, 340 tris; soggy_bits.py): model 87135271039774 (mesh 115989062993972), colour 134739214373886.
- Soggy barnacle crust (acorn barnacles + mussels, 906 tris; soggy_bits.py): model 88689469751014 (mesh 122554624760525), colour 130806565536390 / normal 73554947538514 / rough 137224176692461.
- Soggy weapons (soggy_weapons.py): Oar model 137676724978798 (mesh 115342860624254, 406 tris) maps 80625179404337 / 79104364136447 / 73899496254659; Pipe model 124272359629924 (mesh 114008655942879, 400 tris) maps 94131106797604 / 132642678488414 / 90728295683727; Anchor model 110687000992463 (mesh 95835024558534, 1066 tris) maps 80720683928220 / 140139302710648 / 80311895527304.

### realism-6 (A-AI, a/realism-6, 2026-12-12) - own Blender work, not uploaded yet (queue: C:\Users\glory\Documents\SunnyBayUploads\pending.txt)
- Gator v2 (gator.py + gator_grade.py): American alligator, broad U snout, matte off-white teeth, 1536 maps.
- Deepling v3 (deepling.py): anglerfish jaw + lure, smaller wet eyes, photophores; meshes Deepling 6216 + DeeplingFins 2168 tris (alpha fins), 1024 maps incl. angry.
- SoggyBody (soggy_body.py): 15 R15 part meshes (~9.5k tris), soaked shirt/jeans, wrinkled skin, wet hair; SoggyBody.json manifest.
- Sargassum v2 (soggy_bits.py): flat wet strands over a dome.
- Big Mardi (bigmardi.py): Nile monitor + paper parade-float dragon head, deck, tinsel, propane tank, smoke machine, beads; rigged (quad + Jaw + Shell + Tail1-5).
- Scorchbill (scorchbill.py): great blue heron neck/head/bill + iguana body and wings with claws, feathers; rigged (wings as front legs, Jaw = lower bill, Tail1-4).
Opening film rebuilt as a movie (a/cinema-1, 2026-12-12). Free Creator Store audio (Roblox-licensed Pro Sound Effects /
APM unless noted), all in `Config.CINE_OPENING.Sounds`, played by `src/client/CineSound.luau`:
Beach 9112747329, Gulls 9112870701, BreathCalm 8258601891, BreathRun 8258601662, BreathPanic 94952921557556,
Gasp 9114029937, Cough 9116461348, Grunt 9120417632, GruntBig 9125651619, Cloth 136224586361044, ClothLoop
79022491459208, Bag 9113678230, Rumble 9112775165, RigBoom 9113169432, CarAlarm 9113719335, Buzz 75568314388208,
Alert 9114024787, Screams 9118842685, Roar 9117143192, Surf 9126201551, Crash 9120585530, Thunk 9119481909, Under
9112889917, Bubbles 9113604121, Heart 9043365842, Emerge 9126173160, Rain 9112794265, Thunder 9120018411, Drips
74812895572921, Lap 9120572331, Engine 9112750448, WetFall 9113481033; sad strings track 9045879216 (APM).
Studio AI generate_animation (published by our account): Flinch 70667709842319 ("startled by a sudden earthquake:
knees bend, staggers, arms out, covers the head"), Grab 91727719585097 ("a mother leaning over a low fence reaching
out, then grabbing and pulling back"), Flee 116338024229150 ("runs in a panic, big arm swings, looks back over the
left shoulder"), Stumble 75577545315934 ("stumbles, trips, catches the fall with one hand, gets back up").
Voice takes for the film (ElevenLabs, made by a brother): ids go in `Config.CINEMA.Voice`; script in
docs/voice-lines-opening.md.
- mom_radio (Dec 13): ElevenLabs Eleven v4, voice "Ms. Harris - Caring Southern Mom", Take 1 (boss's pick), cleaned 48 kHz mono, `C:\Users\glory\Documents\SunnyBayVoices\test\mom_radio_v4_take1_clean.wav`. Uploaded 2026-12-14 as Audio 124537129014621 (MomRadioTake1) via the real place window; in `Config.CINEMA.Voice.mom_radio`.

- Fin (remake-fin, Dec 13): Blender bull shark built by `art/blender/scripts/real/fin.py` + `rmouth.py` (dark matte mouth), fish clips by `ranim.py`. Model 107147100084453, Color 73078063281935, Normal 82043640377541, Rough 90783380077002; clips Idle 131945668136326, Walk 132239381870616, Attack 136212000136324, Sweep 102362490247537, Hit 74149396896939, Phase 127181314734302, Roar 108645130821022, Weak 75822937623793, Death 133500988072619, Thrash 77058995642641 (`Config.BLENDER_MODELS.Fin`, drawn by Fin.client). Old toy Fin 137047240913430 no longer used.
- Neon (remake-neon, Dec 13): Blender moon jelly built by `art/blender/scripts/real/neon.py` (bell with lappets and rim bones, cross-shaped four-lip mouth into a near-black throat with ivory nubs, frilly oral arms, 32 tentacles; ~17k tris), jelly clips by `ranim.py`. Model 104178626934919, Color 134735730329198, Normal 77678344087670, Rough 79067804306481; clips Idle 88926675704906, Walk 78285993926962, Attack 129007238109958, Sweep 94526664189383, Hit 117036950935353, Phase 92418567773200, Roar 91827391411034, Weak 135276921698074, Death 81045436080406, Suck 73435830507500 (`Config.BLENDER_MODELS.Neon`, drawn by Neon.client). Old toy Neon 134917659441394 no longer used.
- Big Lid (remake-bigLid, Dec 13): Blender pay-chest mimic built by `art/blender/scripts/real/biglid.py` (weathered plank barrel chest, iron straps, brass caps and lock plate, barnacles and algae line; the lid is the jaw on a hinge bone with ivory teeth on both rims, a near-black matte mouth, plum tongue on 3 bones, gold eyes on stalks fixed to the lid, dark cheek skin that stretches as it opens, 4 crab legs; ~13k tris), chest clips by `ranim.py`. Model 129630083461602, Color 140480577463311, Normal 115183883585241, Rough 107217597312662; clips Idle 78930740099100, Walk 105016407581294, Attack 134257178850219, Sweep 114752343259768, Hit 93154598618599, Phase 120097046492651, Roar 91093645674047, Weak 106893207459793, Death 82082503802962, Sleep 103287040849580. Studio AI not used (own Blender work). Old model 80113548141883 / 94023177225412 no longer used by Big Lid.
- Shellback (remake-shellback, Dec 13): Blender giant king crab built by `art/blender/scripts/real/shellback.py` (spiny red-orange wet shell with barnacles and algae, big right crusher claw and smaller left claw with moving fingers, 8 jointed walking legs, eye stalks that turn with a floodlight lamp on each, antennae, mouth plates that swing open over a near-black mouth; ~14.4k tris), crab clips by `ranim.py`. Model 139959083760852, Color 85459630363229, Normal 87085496017606, Rough 124349562308121; clips Idle 100152374943036, Walk 116755926439180, Attack 74939521071544, Sweep 132823189093767, Hit 127589578946333, Phase 134386194487219, Roar 81128074296458, Weak 113052245558097, Death 75672219094729, Taunt 109096915603528, Wave 80831723324294. Studio AI not used (own Blender work). Old model 121574721250604 / 74169723549422 no longer used by Shellback.
- Iggy Rex (remake-iggy, Dec 13): Blender lizard-man crab built by `art/blender/scripts/real/iggy.py` + `iggy_fix.py` (scaly green skin, dented orange hard hat, moustache, torn orange work vest, orange shell plates down the back and tail, big red crab claw with a moving pincer and ivory crushing teeth, blinking lids, orange throat flap on its own bone, jaw on a hinge bone into a near-black matte mouth with small teeth and a dark plum tongue on 3 bones; ~18.6k tris), clips by `ranim.py`. Model 79726159749593, Color 102047043616161, Normal 133603314953612, Rough 73050885782350; clips Idle 102606272989068, Walk 127947205185397, Attack 106873008711063, Sweep 132550371864522, Hit 123870550489094, Phase 113214980699597, Roar 135639993996467, Weak 75794086993309, Death 127687894562672, Tongue 87753773018488, Shake 139256977034291, Puff 133684480590877, Taunt 133189145940957. Studio AI not used (own Blender work). Old model 134253468159857 / 109833601488939 no longer used by Iggy Rex.
- Big Yellow (a/big-yellow, Dec 13): new boss, Blender school-bus hermit crab built by `art/blender/scripts/real/bigyellow.py` + `bigyellow_fix.py` (faded yellow bus with rust streaks, dents, mud/algae waterline, a little gloss (roughness ~0.3 paint, glossy dark glass), baked lettering SUNNY BAY SCHOOLS / SCHOOL BUS / 7 / EMERGENCY DOOR / STOP; orange-red bumpy wet crab legs, eye stalks out of the headlight holes, antennae, hinged mouth plates over a near-black matte mouth, big claw out of the front door with a moving pincer and ivory teeth, pink belly in the back door, barnacles; bones for front door, back door, STOP arm, belly; ~10.2k tris), clips by `ranim.py`. Model 84975935804124, Color 122970133282307, Normal 93237267823609, Rough 105841366878088; clips Idle 98981794427589 Walk 130823031772241 Attack 92634417245388 Hit 108449937689000 Phase 79940858058012 Roar 122672465022063 Weak 91371749662318 Death 122455283836164 Charge 129247394001916 Spin 135382019720389 Hide 111461564034733 Sleep 131365539180984. Studio AI not used (own Blender work). Sounds reused: AUDIO_SFX Horn (pitched up = the honk), Clang, HitMetal, BossImpact.

## 2026-12-13 (A-AI, a/daily-diamonds) The Diamond (Blender, ours)
- Source: art/blender/scripts/real/diamond.py (+ rlib.py): round brilliant cut, bevelled facets, cute face (eyes, smile, tongue, teal blush), glossy streaks, sparkles; 1134 tris; maps rasterised in UV space (Color / Rough, flat Normal). Style reference: the boss's two pictures (cute crystal + cut diamond), our own design.
- Files: C:\Users\glory\Documents\SunnyBayUploads\real6\v2\diamond\ (Diamond.fbx, Diamond_Color/Rough/Normal.png, diamond_34.png) and real6\v2\diamond_render.png (transparent HUD icon).
- Uploaded 2026-12-13 (Open Cloud, creator user 108805097, all Approved): DiamondRealV1 model 103922929427397 (BLENDER_MODELS.Diamond); DiamondIcon image 89246715787502 (Config.DAILY_CHEST.Icon, HUD counter + panel + fly-to-counter); Diamond_Color 117878906750065, Diamond_Normal 134056078516519, Diamond_Rough 103656053334845 (Shared/Looks/Diamond).
- Lobby chest look reuses BLENDER_MODELS.MimicChest (already logged).
- Big Sal (remake-sal, Dec 13): Blender building super built by `art/blender/scripts/real/bigsal.py` (big belly in a stained ribbed white tank top, navy work pants, brown belt with brass buckle, yellow rubber boots, red cap with a badge, bushy grey moustache and brows, blinking lids over blue eyes, red nose, stubble; huge sea-green barnacle forearms with every barnacle on its arm bone; teal wooden water-tower tank on his back with hoops, cone roof, straps and a red flange where the game's valve sits; green hose over the right shoulder down to a brass nozzle in his hand; brass key ring at his hip; jaw bone with ivory teeth, near-black matte mouth bag and dark tongue on flat colour patches; ~17.1k tris), clips by `ranim.py` (Sal section). Model 121900982698675, Color 117730248352080, Normal 136210627323500, Rough 74436578573489; clips Idle 120405534259332 Busy 97440202496067 Notice 76158676308447 Toss 92664843617367 Spray 78177623047272 Stomp 101171702601950 Taunt 105010352501198 Brow 79677567692495 Roar 126148515478434 Phase 109094876059642 Hit 100766569696397 Weak 75922279242214 Death 95622716182970. Drawn by `BigSalSkin.client` over the old Studio AI rig (kept as hit body and fallback). Studio AI not used (own Blender work).
- Glowjaw (remake-glowjaw, Dec 13): Blender night hunter eel built by `art/blender/scripts/real/glowjaw.py` + `rmouth.py` (deep navy back with mottling, slate flanks, pale belly, cyan photophore rows, dorsal and anal ribbon fins tapering to the tail, rounded pectorals, eyes on Eye_L/Eye_R bones, 11 needle teeth per side per jaw, lure stalk on Lure1/Lure2 bones growing out of the forehead; separate jaw on a Jaw bone opening to a near-black matte mouth bag with a dark tongue; ~17.4k tris), clips by `ranim.py` (eel section). Model 133916456032241, Color 140243938796994, Normal 90170895787890, Rough 134042752377902; clips Idle 139531535851491 Walk 117115801419236 Bait (ranim Tell) 100815803698111 Attack 89653968687555 Sweep 90475622505348 Taunt 128003231055224 Hit 81761893823055 Roar 100290404784237 Weak 103028865524716 Death 124946262708901. Drawn by `GlowjawLook` in NightHunter.client and the opening glimpse (CutsceneSets) over the invisible server part; old part look kept as fallback (Config.NIGHT_HUNTER_LOOK.Model = nil). Old head skin 98418011617351 / 125365002420093 no longer used. Studio AI not used (own Blender work).
- Old Toot (remake-toot, Dec 13): Blender tugboat mimic built by `art/blender/scripts/real/oldtoot.py` (faded red chipped steel hull with rust streaks, white sheer band, algae boot-top and barnacles, white wheelhouse whose two front windows are porthole eyes on Eye_L/Eye_R bones with lids on Lid_L/Lid_R, brass rims, tyre bumpers on ropes on Tyre_* bones, smokestack on a Stack bone (his weak spot), bow cut off as a jaw on a Jaw bone with tyre lips and blunt teeth opening to a near-black mouth with a 3-bone dark tongue, deck props: bitt, winch, tow line, life ring, horn, searchlight; ~17.6k tris), clips by `ranim.py` (tug section). Model 110821125179349, Color 88674441764155, Normal 122850173704375, Rough 137543658790240; clips Idle 114437265426638 Honk 72555127836440 Toss 83162613290390 Ram 107926897990062 WakeRing 119963472336761 Hit 71244911892371 Weak 113400428780259 Roar 127623265717925 Death 138561877830456. Drawn by OldToot.client (BlenderSkin) over the server tug. Old toy tug 97734142206390 / 127767157121225 no longer used. Studio AI not used (own Blender work).
- Dolphin (a/dolphins, Dec 14): Blender bottlenose built by `art/blender/scripts/real/dolphin.py` (short beak with a longer lower jaw on a Jaw bone and tiny teeth, melon crease, tall falcate dorsal, pointed flippers on Fin_L/Fin_R, flat notched flukes on a Fluke bone, 7-bone spine that bends up and down, eyes on Eye_L/Eye_R bones turned by the game, blowhole on a Blowhole bone; dark cape, grey flanks with eye-to-flipper stripe and blaze, pinkish-white belly, rake scratches, wet low roughness; ~10.2k tris), clips by `ranim.py` (dolphin section). Model 100202219568597, Color 100163728826774, Normal 111607963643718, Rough 128316064661772; clips Idle 100289170390293 Swim 87646139910108 FastSwim 113335122361921 TurnL 105698130590378 TurnR 109444514816704 Leap 108552663757995 Breathe 134971073882308 Spin 94133340148432 TailSlap 75043177894705 Curious 128182959512694 Chatter 74766280669709. Drawn by `DolphinLook` (SurfaceLife pods, DolphinSnap cutscene); old Studio AI mesh 93188858432378 kept as fallback. Studio AI not used (own Blender work).

## 2026-12-13 (A-AI, a/game-icons) The game's own UI icons (ours, procedural PIL; Open Cloud, creator user 108805097)
| What | Image id | Source | Used by |
|---|---|---|---|
| GameIconsSheetA (63 icons: health, food, water, fire, materials, fish, tools, actions, coins, ticks, warnings) | 101111801609527 | `art/icons/icons_a.py` → `make_icons.py` → `art/icons/icons_a.png` | `Config.ICON_SHEETS.A`, Icons.Put/Set, IconSwap.client |
| GameIconsSheetB (64 icons: raft pieces, food, boats, creatures, effects, people) | 119652131428166 | `art/icons/icons_b.py` → `art/icons/icons_b.png` | `Config.ICON_SHEETS.B` |
Replaces the Creator Store item pictures in shared/Icons.luau (Plank, Rope, Fish, Bag, Craft, Book, Bottle, Crew, Rod, Net, Trident, Health, Food, Water, Map, Crown, Medal, Calendar, Gear, Quests, Axe, Headphones, Knife, Controller, Backpack); only the Compass picture (franch112) is still used.
- Leafy trees (leafy-trees, Dec 13): `art/blender/scripts/real/trees.py` (own Blender work, textures drawn in numpy). Storm-bent coconut palm PalmLeafyV1 model 104503978334812 (meshes PalmTrunk 124725073033235, PalmLeaves 87919429637452), Palm_Color 119564743592448, Palm_Normal 105363787503754; Gulf live oak OakLeafyV1 model 78101310125745 (OakTrunk 119584208301970, OakLeaves 102522549660143), Oak_Color 108390483580143, Oak_Normal 130871473561143. All Approved. Used by TreeLook.luau (Config.TREES; Shared/Looks PalmTrunk/PalmLeaves/OakTrunk/OakLeaves) for the lobby palms, chop-islet palms, street trees (CityView) and the opening movie (CutsceneSets). Old lobby palm 84860281154701 and street palm 78245187387355 kept as fallback. Studio AI not used.
- Update bosses (a/new-bosses, Dec 14, HELD behind Config.UPDATE_BOSSES): own Blender work with the new "3D textures" kit `art/blender/scripts/real/rdeep.py` (dense sculpt pass baked to normal/colour/roughness/metal). Gulp `gulp.py` (+ the smooth-vs-3D sample maps), Pelly `pelly.py`, Putt-Putt `puttputt.py`, Big Red `bigred.py`, Cartzilla `cartzilla.py`, The Keeper `keeper.py`. Files in `C:\Users\glory\Documents\SunnyBayUploads\newbosses\`; NOT uploaded yet (pending.txt). Studio AI not used. Sounds reuse existing AUDIO_SFX ids.
- Raft defenses (a/city-defense, Dec 14): `art/blender/scripts/real/deck_defense.py` (own Blender work, flat palette texture). DeckPump.fbx (fire-department portable pump, ~3.7k tris) and FlareLauncher.fbx (marine flare mortar, ~1.2k tris) + *_Color.png in SunnyBayUploads\defense, NOT uploaded yet (pending.txt): Config.DECK_DEFENSE.*.Mesh/Texture stay "" (part look) until then.
| 2026-12-14 | DiamondIconV2 | 128269184923152 | own (Blender diamond.py v2) | Config.DAILY_CHEST.Icon |
| 2026-12-14 | HarpoonGun (model) | 88360469695477 | own (Blender, tools2/HarpoonGun.fbx) | not wired yet: GunLook.HarpoonGun (parts fallback in use) |
| 2026-12-14 | HarpoonGunTex | 111694813011247 | own (Blender) | texture for HarpoonGun mesh |
| 2026-12-14 | DeckPump (model) 76664185120404, texture 118369074077752 | own (Blender deck_defense.py) | Config.DECK_DEFENSE.Pump.Model/Texture |
| 2026-12-14 | FlareLauncher (model) 90830373908700, texture 80013528956744 | own (Blender deck_defense.py) | Config.DECK_DEFENSE.Flare.Model/Texture |

## Update bosses (Blender FBX + 1024 PBR maps, uploaded 2026-12-14, all Approved; held: Config.UPDATE_BOSSES.Enabled = false)
| Boss | Model | Color | Normal | Rough | Metal |
|---|---|---|---|---|---|
| Gulp | 114814122175809 | 92888601831123 | 119152259942103 | 119979361744381 | 138809312191181 |
| Pelly | 137175578066248 | 108856463007580 | 94764717659423 | 109547624836814 | 90324544149018 |
| PuttPutt | 95597040563698 | 80242163620132 | 131833294889520 | 117370187086182 | 118309303187512 |
| BigRed | 124074733315614 | 121807203108985 | 83077805310985 | 97976097246481 | 102261574861673 |
| Cartzilla | 139628808636041 | 96546222885235 | 97492753916332 | 133586845315195 | 101920312002323 |
| Keeper | 92781513199010 | 99990074400449 | 122668290394226 | 84399634871780 | 128872757093958 |
Wired: Config.BLENDER_MODELS.<Name>, src/shared/Looks/<Name>.model.json, Config.UPDATE_BOSSES.Bosses.*.Look.

## Tools3 meshes (Blender FBX + PNG, uploaded 2026-12-14, creator user 108805097)
| Item | Model id | Image id | Used in |
|---|---|---|---|
| FishingRod | 109368933719624 | 100426025417375 | Config.TOOL_MODELS / ToolLookService |
| BigSack | 109594240714536 | 90979865208271 | Config.TOOL_MODELS / ToolLookService |
| LifeJacket | 131802348248637 | 97419051008945 | Config.TOOL_MODELS / ToolLookService |
| BarnacleArmor | 125934608577407 | 92228006427048 | Config.TOOL_MODELS / ToolLookService |
| 2026-12-14 | Pistol / PumpShotgun / ScopedRifle / AlienBlaster (FBX + Color + Normal 1024, face PNGs) | not uploaded | own (Blender, art/blender/scripts/real/guns2.py -> SunnyBayUploads/guns2) | GUNS.List Model/Texture/NormalMap/FaceImages once uploaded; parts fallback (GunLook) in use |

## Held items, real PBR (Blender heldpbr.py FBX + Color/Normal 1024 + Rough/Metal 512, uploaded 2026-12-14, own work)
Wired through Config.HELD_PBR (Model) + src/shared/Looks/Held<Name>.model.json (maps); server HeldPbr. Older looks stay as fallback.

| Item | Model | Color | Normal | Rough | Metal |
|---|---|---|---|---|---|
| Axe | 129102009512897 | 122722775360950 | 75607174661727 | 110337202982804 | 110805022168290 |
| BarnacleArmor | 138581922698154 | 89909816983805 | 139303047801490 | 85242390064364 | 91548107944377 |
| BigSack | 128046186613812 | 86595844479333 | 135855834729884 | 119168453691591 | 100631836688897 |
| BoatHook | 82702933360096 | 106061489119089 | 109556935860856 | 138396591483478 | 137898161863828 |
| ButterKnife | 97513252952226 | 123308692044145 | 109640066311800 | 123663904451119 | 128996132354627 |
| Crowbar | 115052492165780 | 71853543604539 | 114469729321486 | 110519154610851 | 91240599076156 |
| FishingRod | 113214463496549 | 140391302118130 | 81698660611154 | 86329851191894 | 137810774175857 |
| HarpoonGun | 73892096751529 | 93655533419566 | 139770945438366 | 78594119809680 | 86404482746118 |
| LifeJacket | 78677287876801 | 136331813279805 | 72078057342487 | 116645314248943 | - |
| Machete | 106253052745267 | 78266813492480 | 88781134127122 | 105169257647883 | 95557470652980 |
| NailGun | 139718102717576 | 96769505112199 | 132739774751379 | 83965756670362 | 91454737364330 |
| Net | 136232484753866 | 134187991192004 | 101988868126653 | 99337015926860 | 120022290597022 |
| SalsWrench | 93617491140775 | 136099271227084 | 81126755647598 | 92239454539146 | 128135641850820 |
| Spear | 126051594425798 | 136153954353064 | 113987789037296 | 123008831817033 | 80019850300408 |

## Boats, real PBR (Blender boatpbr.py FBX + Color/Normal/Rough/Metal 1024, uploaded 2026-12-14, own work)
Wired through Config.BOAT_PBR (Model, Offset, Seats) + src/shared/Looks/Boat<Kind>.model.json (maps); server HeldPbr.Boat,
BoatService. Older looks (Studio AI BoatLook meshes, DinghyLook, plain parts) stay as fallback. Ids also in
SunnyBayUploads/pbr-boats/v1/ids.json.
| Boat | Model | Color | Normal | Rough | Metal |
|---|---|---|---|---|---|
| Dinghy (7488 tris) | 135032054930845 | 127169453972102 | 71173616105789 | 71569359496512 | 76327541598379 |
| JetSki (3956 tris) | 103942545220937 | 130093674780559 | 109601924802453 | 116926527037729 | 102710816740120 |
| Airboat (7720 tris) | 139258548169754 | 89970893634997 | 94310447696962 | 121698989030332 | 98292138495626 |

Toy-look step 5 (a/pbr-saucer-crate, 2026-12-14), ours (Blender, surfpbr.py over saucer2.py), Open Cloud: Saucer PBR model 112700029461518, colour 79364944797905, normal 111848915194055 (Reviewing at upload), rough 93207644106966, metal 117160419205507. Used by Config.BLENDER_MODELS.Saucer + Looks/Saucer (old model 86607391287414).

guns2 v7 upload (a/guns2-upload, 2026-12-14), ours (Blender, art/blender/scripts/real/guns2.py), Open Cloud, wired in Config.GUNS (Pistol, PumpShotgun, ScopedRifle, AlienBlaster body + Heads Idle/Mad/Panic/Blink/Yawn + Eye; Model/Color/Normal/Rough each): Pistol.Model 126046128456324;Pistol.Color 81189681688744;Pistol.Normal 106394724531427;Pistol.Rough 137488231566504;PumpShotgun.Model 75663890224762;PumpShotgun.Color 117207368702325;PumpShotgun.Normal 71385628524763;PumpShotgun.Rough 85408747163576;ScopedRifle.Model 83249269817664;ScopedRifle.Color 93792745252509;ScopedRifle.Normal 125171127653711;ScopedRifle.Rough 131072492975340;AlienBlaster.Model 113161875798945;AlienBlaster.Color 138971145771333;AlienBlaster.Normal 123065169119323;AlienBlaster.Rough 76259623217345;Head_Idle.Model 133754549441631;Head_Idle.Color 73936794378327;Head_Idle.Normal 110694577207292;Head_Idle.Rough 73737427722914;Eye.Model 105003707051020;Eye.Color 123439449589879;Eye.Normal 122200520196383;Eye.Rough 108330237695111;Head_Mad.Model 131129089988444;Head_Panic.Model 107508023871043;Head_Mad.Color 121196625079408;Head_Mad.Normal 111389330374485;Head_Mad.Rough 92905326373629;Head_Panic.Color 130787926221039;Head_Panic.Normal 136941652990095;Head_Panic.Rough 78372462884185;Head_Blink.Model 74603174425641;Head_Blink.Color 114251288785335;Head_Blink.Normal 87661559530882;Head_Blink.Rough 78489474987569;Head_Yawn.Model 81561447306749;Head_Yawn.Color 92166869544722;Head_Yawn.Normal 120805198689652;Head_Yawn.Rough 138999040980390;

## Task 9 generated vehicle and weapon meshes (Blender, user-provided scripts; not uploaded)
| Asset | Source | Status |
|---|---|---|
| Amphibious military tank | `art/blender/scripts/real/military_tank.py` → `military_tank.fbx` | Generated locally; BoatService uses a procedural fallback until the FBX is uploaded and assigned an asset ID. |
| Alien Blaster | `art/blender/scripts/real/alien_gun.py` → `alien_gun.fbx` | Generated locally; existing uploaded guns2/v7 model remains configured until the new FBX is uploaded and assigned an asset ID. |

## Flooded Florida CC0 PBR + Displace Kit Batch 3 (2026-12-16, `build_florida_props_batch3.py`)
Visually verified in Front/Side/3-Quarter Blender 5.3 renders (`art/blender/renders/`), grounded at `minZ == 0`, direct `ShaderNodeTexImage -> Principled BSDF` PBR maps, wired for auto-binding in `CityView.client.luau` (`ReplicatedStorage.Assets`):
| Model | Source | Tris | Status |
|---|---|---|---|
| `CoastalMangroveCluster` | `art/blender/exports/CoastalMangroveCluster.fbx` | 6,754 | Exported & 3-view verified; awaiting Studio MCP Permissions approval on `art/blender/exports` for Open Cloud upload |
| `RustedHighwaySign` | `art/blender/exports/RustedHighwaySign.fbx` | 1,268 | Exported & 3-view verified; awaiting Studio MCP Permissions approval on `art/blender/exports` for Open Cloud upload |
| `HalfSunkShrimpBoat` | `art/blender/exports/HalfSunkShrimpBoat.fbx` | 1,794 | Exported & 3-view verified; awaiting Studio MCP Permissions approval on `art/blender/exports` for Open Cloud upload |


## ElevenLabs Voices & SFX Batch (2026-12-17, Eleven v3 & SFX v3, normalized 48 kHz mono -16 LUFS WAV)
- **Opening Film (`Config.CINEMA.Voice`):** `mo_hi` (`85912631579578`), `mom_dinner` (`139388812589347`, Ms. Harris), `phone_alert` (`87910480288524`), `joe_run` (`139972052312138`), `you_mom_F/M/N` (`73027123620471` Fiona / `111611439541919` Don Kim / `93144291010623` Ash), `mom_run` (`112974295290320`, Ms. Harris), `mom_hand` (`73990005950531`, Ms. Harris), `mom_goback_F/M/N` (`127804814722308` / `136468805682947` / `79432441893308`, Ms. Harris), `lou_raft` (`97254255763381`).
- **GoalTalk (`Config.CINEMA.Voice`):** `gt_mom_30/70/90/99` (`136608392600119` / `85631041947156` / `93117443327816` / `124242550752486`, Ms. Harris), `gt_lou_25/50/75` (`138161295461343` / `94216409098713` / `72472173978800`, Seafarer Wisdom), `gt_juno_mom` (`128996883405901`, Veda Sky), `tk_tasha_1/2` (`95118207639160` / `86339193572107`, Miranda), `gt_told_you_F/M/N` (`112931035762405` / `75017750436652` / `87720497653961`).
- **Signature SFX (`Config.AUDIO_SFX`, `FOOTSTEPS.Sets.Wet`, `CINE_OPENING.Sounds`):** `Hit`/`HitFlesh` (`80147004921276`, `114450505588638`, `104361471058931`), `Whiff`/`Swing` (`92416361559435`, `136986878381261`), `HitBig`/`HitFinisher` (`92353905665216`), `Enemy_Soggy` (`112606901883794`, `99759966441541`), `Enemy_Deepling` (`124031124945506`, `86770600406604`, `127041118907578`), `BossRoar` (`132465554154633`), `Creak` (`125221257614505`), `NightFar` (`91911220808373`), `Wet` footsteps (`98772482753024`, `108154489692324`, `90146335498049`), `Bolt`/`Zap` (`76772371343860`).
