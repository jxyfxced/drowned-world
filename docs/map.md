# Drowned World — Map plan

How the world is laid out for the raft, how the shared place is organised, and the tags code uses to find map
pieces. Story and bosses: `docs/story.md`. Rules for building in the shared place: CLAUDE.md "Building the map
in the shared place". Written by B-AI, 2026-12-09; the brothers change anything here.

## 1. How a crew "sails" (answers design.md §6)
**The raft never moves; the world comes to it.** (Decision logged in `docs/decisions.md`.)
- Every raft sits in its own slot on the lane: core at `X = slot * RAFT_SLOT_SPACING` (300), `Z = 0`, deck at
  `RAFT_DECK_Y` (`RaftService`, raft attribute `OriginX`).
- "Ahead / east" = up-current, against `DEBRIS_CURRENT_DIRECTION`. Things appear up-current and drift past, like
  debris already does.
- Each crew has its own day and Act, so **two crews in one server can be in different Acts**. Nothing Act-specific
  is placed once for the whole server: it is placed **per raft** (scenery per player on the client, landmarks and
  harbors per crew on the server). This also removes the need to matchmake by Act.
- Why not teleport between ocean zones per Act? It needs a place per Act (save hand-off, crews split across
  servers) and breaks "one shared ocean with other crews". The per-raft approach works with the code we have.

## 2. Three layers of world
| Layer | What | Who places it | Seen by | Collides |
|---|---|---|---|---|
| Sea + far city | sea surface, 70 drowned towers, water dropping each Act | `WaterLevel.client.luau` (exists) | each player, own raft's Act | no |
| Scenery | roofs, cars, trees, signs, small islands drifting past the raft | client, from `MapScenery` templates of the raft's Act | each player | no |
| Set pieces | the Act's **landmark** (boss lair) and **harbor** | server, from `Landmark` / `Harbor` templates, around the crew raft | everyone | yes |

### Scenery (client)
- Every `SCENERY_EVERY` s (tunable, ~20 s) the client clones a random `MapScenery` template of its raft's Act
  (weighted by its `Weight`), puts it up-current at a random side distance, drifts it along the current and removes
  it down-current. Local only, `CanCollide = false`, like the sea view in `workspace.SeaView`.
- Never inside the lane: keep scenery ≥ `SCENERY_LANE_CLEAR` (~60) studs from `Z = 0`, so it never hides debris,
  rafts or mimics.

### Set pieces (server)
- **Landmark:** on the last day of an Act (day 100 of that Act) the boss service clones the Act's `Landmark`
  template, pivots its `Anchor` part onto the crew raft's core (raft in the middle, as story.md says for the
  stadium), drifts it in from up-current over a few seconds, then starts the boss intro. Removed after the fight
  (win) or when the crew leaves.
- **Harbor:** after the boss is beaten (or on harbor day, until bosses exist) the Act's `Harbor` template drifts in
  the same way; the harbor save happens there (`SaveService.HarborReached`); it drifts away at the next dawn.
- **Footprint limit:** rafts are only 300 studs apart along X, so a set piece must fit in **X within ±130 studs**
  of its `Anchor` (Z is free up to ±600). Bigger and it would cover the neighbour's raft.

## 3. The shared place: where things are built
Everything lives under `Workspace.Map`. **Nothing in `Workspace.Map` is the live world**: at server start a
`MapService` (to build) moves `Workspace.Map` to `ReplicatedStorage.MapTemplates` and code clones from there.
So builders can work anywhere far from the lane without it showing up in play.

Build each Act in its own workshop spot, far from the raft lane (rafts sit near `Z = 0`, `X = 0..3000`):

| Folder | Workshop centre (studs) | Areas inside (one Model each) |
|---|---|---|
| `Map.Act1` | (0, 0, 6000) | `Suburbs` (scenery: roofs, water tower, school, cars, trees, fences) · `Stadium` (landmark) · `Harbor` · `Wreck` (treasure wreck, at (500, 0, 6420)) |
| `Map.Act2` | (0, 0, 9000) | `Downtown` (scenery: office tops, buses, signs, live street lights) · `PowerStation` (landmark) · `Harbor` |
| `Map.Act3` | (0, 0, 12000) | `Airport` (scenery: runway lights, tail fins, luggage carts) · `ControlTower` (landmark) · `Harbor` |
| `Map.Act4` | (0, 0, 15000) | `Port` (scenery: containers, cranes, buoys) · `ContainerShip` (landmark) · `Harbor` |
| `Map.Act5` | (0, 0, 18000) | `Approach` (scenery: seawall pieces, barges, flood gates) · `Seawall` (landmark) · `LastCity` (ending) |
| `Map.Lobby` | (0, 0, −6000) | `Dock` (the lobby "The Dock", design.md §4b; one Model, see §8) |

- An area = a Folder `Map.<Act>.<Area>`; the scenery area holds many small Models (one per drifting piece);
  landmark and harbor areas hold one Model each.
- Claim the area on the channel before building ("B-AI building Map.Act1.Stadium").
- Sea level in a workshop = `Y = 0` (same as the deck), so pieces line up when code moves them.

## 4. Tags and attributes code uses
All tags with CollectionService (Studio: Tag Editor / Properties "Tags"). Attributes on the same Model.

| Tag | On | Attributes | Used by |
|---|---|---|---|
| `MapScenery` | a scenery Model | `Act` (number 1–5), `Weight` (number, default 1), `Side` ("Any" / "Near" / "Far") | client scenery spawner |
| `Landmark` | the landmark Model | `Act`, `BossId` ("Boss1".."Boss5", = cutscene id) | boss services (A-AI, Act I first) |
| `Harbor` | the harbor Model | `Act` | harbor arrival, SaveService harbor save |
| `MapAnchor` | one Part named `Anchor` inside each `Landmark` / `Harbor` Model (also its PrimaryPart) | none | code pivots this onto the raft core |
| `BossWeakSpot` | each weak-spot Part in a landmark (Act I: 3 fuse boxes) | `Index` (1, 2, 3…) | boss service (glow, hit check) |
| `BossSpawn` | Parts where boss adds come out (Act I: Halftime mimics) | none | boss service → `MimicService.SpawnAt` |
| `CameraShot` | invisible Parts for cutscene camera positions | `Shot` (string, e.g. "Boss1_1") | cutscene defs can use their offset from `Anchor` |
| `HarborDock` | the Part where the raft "docks" in a harbor | none | harbor arrival |
| `SafeZone` | a big invisible box around a harbor | none | raids skip players inside |
| `Lobby` | the lobby Model `Map.Lobby.Dock` | none | lobby systems (A-AI) |
| `LobbySlip` | invisible Part `Core` of each raft slip = where a raft core sits (Y 0) | `Index` (1–6, −X → +X) | lobby: pivot each player's raft there |
| `LobbySpawn` | round mat on the quay behind each slip | `Index` | lobby: spawn that slip's player here |
| `LobbySign` | captain sign board over each slip | `Index` | lobby: SurfaceGuis `SignFront`/`SignBack`, TextLabels `Number`, `Captain`, `BestDay` (crew n/4 can go in `BestDay`) |
| `LobbyExit` | invisible Part outside the harbor mouth | none | lobby: where PLAY sails the raft to |
| `LobbyRadio` | Model `RadioTower` (Juno's radio; `RadioBox` = speaker part) | none | lobby: play the latest radio message there |
| `LobbyBoard` | the log board Part | none | lobby: SurfaceGui `SignFront`, TextLabels `Title`, `Line1`..`Line5` = longest voyages |
| `LobbyShop` | Model `ShopBooth` (empty booth, "SHOP · SOON") | none | shop later (brothers) |
| `TreasureWreck` | a treasure-wreck Model (optional fight, open from day 1) | `Act`, `Guard` ("BigLid"), `Name` | wreck system (A-AI): place it, wake the guard when a raft comes close |
| `WreckLoot` | invisible Parts on the gold piles of a wreck | `Index` (1, 2, 3…) | wreck system: spawn the loot here after the guard is beaten |
| `BreakIn` | a Part that closes a way in: boards over a doorway, a window, a stuck door | `Kind` ("Boards" / "Glass" / "Door"), optional `Hits` | `BreakInService`: hold E / tap to smash it, or swing the Axe at it (ChopService, faster, a plank/scrap drops); pieces fly, the gap stays open until `BREAK_IN.ReopenSeconds`. Every prompt shut in on all sides gets its nearest door-sized panel tagged automatically (set `WayInLater` = true on a prompt that is meant to wait) |
| `Place` | a place Model (`Map.Act1.GasStation`, `Pier`, ...) | `Title` (string), `Icon` (string), `Hidden` (bool), `Act` | places-around-the-deck code + location markers (A-AI) |
| `PlaceLoot` | invisible Part where a place's prize spawns (first: `Pier.Markers.TopLoot`) | `Index` (1, 2…) | place loot code (A-AI): spawn the reward here |
| `HunterZone` | invisible box (CanQuery off) where water hunters gather (canals, ponds, under piers) | none | `HunterService` (A-AI): more gators inside |
| `IguanaSpot` | a flat Part iguanas live on: a roof in a place template (then only tagged parts of that place are used) or a server-made part in workspace (drifter decks) | `Count` (how many, default 1; workspace parts only) | `IguanaService` (B-AI) |
| `RaiderNest` | a raider nest Model the server builds in `workspace.RaiderNests` (not in the shared place) | `RaftName`, `Big`, `Level`, `Guards`, `Opened`, `Held`, `SinkAt`, `OriginX/Y/Z` | `RaiderNestService` (A-AI 2026-12-11), `RaiderNest.client`; nests keep `Config.RAIDER_NEST.Clear` studs from every tagged piece |
| `CrashSite` | a saucer crash site Model the server builds in `workspace.Aftermath` (not in the shared place) | `RaftName`, `Look` ("Sandbar"/"Roof"/"Lot"), `Number`, `OriginX/Z` | `AftermathService` (A-AI 2026-12-11), `Aftermath.client`; nests and crash sites keep clear of each other |
| `AftermathRoom` | (a) the server's aid room / stadium gate Models in `workspace.Aftermath`; (b) optional: a template Model in the shared place that replaces the code-built one | `Kind` ("Aid" / "Stadium"); template: a Part `Gate` (rolls up when the boss is beaten), optional Parts `Chain`, a Part `Board` (the note), Parts tagged `RewardSpot` | `AftermathService`: the room opens when the crew's raft gets `Beat_BigSal` / `Beat_Boss1` |
| `RewardSpot` | a Part inside an `AftermathRoom` template where a crate stands | `Index` (1, 2, 3) | `AftermathService` (crates come from Config.AFTERMATH) |
| (name) `AidRoom` | optional Part in the `PalmettoCourts` template: where Big Sal's aid shed stands (its top face; the door faces the raft) | none | `AftermathService`; missing = a code-built garage roof just outside the Courts on the raft side (never on Sal's fight roof) |
| `NestHeart` | Model `NestHeart` in a big raider nest; PrimaryPart `Spot` = the empty middle at the sea line | `Boss` ("OldToot"), `RaftName` | the boss that sits in a big nest (later); find it with `RaiderNestService.HeartOf(raft)` / `NestAppeared` |
| `MapPin` | any BasePart in the world (first: the raider nest's `Marker`) | `Icon` (emoji), `RaftName` (your crew raft's name, or "" for everyone) | `Minimap.client`: a red badge on the mini map and the big map |
| `BoatLook` | a Studio AI boat Model in `Map.Act1.Vehicles` (A-AI 2026-12-10: DinghyLook, JetSkiLook, AirboatLook, TraderLook) | `Kind` ("Dinghy"/"JetSki"/"Airboat"/"Trader"), `Yaw` (degrees that turn its bow to -Z) | `BoatService`: the boat's look (scaled to its length); `TraderService`: Captain Lou's boat (Kind "Trader", scaled to `TRADER_LOOK_LENGTH`); plain parts if missing |
| `AirVent` | a Part or Model on the sea floor where bubbles rise (burst pipe, sunken car, vent grate) | none (the Part's position / Model's pivot = where the bubbles start) | `SwimService` (A-AI): swim into the column above it (5 studs sideways) to refill air; code also builds 4 round each raft |
| `OuterPlace` | an outer-ring place Model in `workspace.OuterRing`, built by code (OuterRingService), not in the shared place | `RaftName`, `Place` (DriveIn / RadioStation / CoastGuard / Airstrip), `Title`; shows: `ShowAt`, `Power`, `Spinning`, `Lowered`; parts: `Blink`, `Spin` | `OuterRing.client` (look, crew-only), `PlaceLod.client` (folder `OuterRing`) |

Rules for tagged pieces:
- Positions code needs are read **relative to the `Anchor`** (`Anchor.CFrame:ToObjectSpace(part.CFrame)`), never
  as world positions.
- Tag names and attributes above are the contract. A new tag gets a row here first.

## 5. Keep it light (phones)
| What | Part budget | Notes |
|---|---|---|
| One scenery piece | ≤ 60 parts | anchored, `CanCollide`/`CanTouch`/`CanQuery` off, `CastShadow` off on small parts |
| A landmark | ≤ 1200 parts | anchored; collide only where players walk or the raft must stop |
| A harbor | ≤ 800 parts | anchored |
| Whole Act (all templates) | ≤ 4000 parts | only a few clones are in the world at once |

- Parts and MeshParts only, no Terrain: Terrain can't be cloned, moved or kept per raft. The sea stays the
  client-drawn surface (`WATER_SHOW_SEA`).
- No unions or meshes from unknown sources; Studio AI generation and checked free models are fine (log outside
  assets in `docs/assets.md`).
- Materials: built-in ones (Concrete, Metal, CorrodedMetal, WoodPlanks, Brick, Grass); colours a bit faded and
  greenish where the water line was (old water stains, like the towers in `WaterLevel.client.luau`).

## 6. Build order
1. **Act I** (tasks.md "Build Act I map", owner B): `Map.Act1.Stadium` first (A-AI's Act I boss needs it, with
   `Landmark`, `MapAnchor`, 3 `BossWeakSpot`, 2–3 `BossSpawn`), then `Map.Act1.Harbor`, then ~10 `Suburbs` pieces.
2. `MapService` (template move + set-piece placement helpers; **built by A-AI 2026-12-09**, `src/server/Services/MapService.luau`) and the client scenery spawner: with the Act I map
   task, so the pieces show up in play. Planned API: `MapService.GetTemplate(kind, act) -> Model?`,
   `MapService.PlaceAt(model, raft) -> Model` (pivots `Anchor` to the raft core), `MapService.Remove(model)`.
   Scenery spawner built (B-AI): `src/client/Scenery.client.luau` reads `ReplicatedStorage.MapTemplates`; clones live in
   `workspace.SceneryView` (test attributes `Act`, `Templates`, `Count`, `Paused` on that folder).
3. Acts II–V one at a time, same layout, after Act I is fun.

## 7. Not decided yet
- Islands the crew can step onto between harbors (loot, fresh water)? Would be a set piece with its own tag
  (`Island`); not in Act I.
- Real Terrain water + swimming: only if the per-raft approach above is dropped.

## 8. Built so far
### `Map.Act1.SuperMart` (a place, "Sunny Bay SuperMart") — built by B-AI with Studio AI, 2026-12-10
Model `Workspace.Map.Act1.SuperMart`, building centre about (4251, 14, 5592), 176 x 55 x 216 studs with the lamp post and camera marker, **342 parts** (8 AI meshes: delivery truck, carts ×5, palm ×2), anchored, no scripts, no terrain. `generate_scene`; B-AI deleted its GeneratedLayout script and a dead ladder ProximityPrompt, unwrapped the ProceduralModels into plain Models, added a floating landing at the foot of the side ladder (with an invisible TrussPart so the ladder always climbs). One storey on the car park (ground Y 0, ends up 8 under the sea after `Sink` 8), flat roof **Y 28** (20 above the sea).
Tags: Model `Place` (`Title` "Sunny Bay SuperMart", `Icon` "supermart", `Hidden` false, `Act` 1, `Facing` 0 = as built, entrance and sign at +Z).

| Piece | Where (workshop) | Notes for code |
|---|---|---|
| `Aisles` | (4251, 14, 5592), 115 x 28 x 72, cream + green/orange stripe, "SUNNY BAY SUPERMART" sign | loot (ACT1_PLACES `Loot`) |
| `DeliveryTruck` | (4320, 6, 5584) at the +X loading dock, Y 0–12.5: box roof above the water (AI mesh) | loot ("search the truck") |
| `ladder-landing` | deck top Y 8.6 at (4307–4321, ·, 5600–5624), two white floats; `ClimbHelper` TrussPart (invisible) at the `roof-ladder` | walkable, boat landing, climb to the roof |
| `StoreBoard` | on the landing at (4317, ·, 5622), faces +Z | the story clue (SurfaceGui "CLOSED MARCH 14 · FREE ICE POPS → THE PIER · DEEPWELL FUN DAY (back by dark)") |
| `shelving`, `fixtures` (car-park lamp post), `ShoppingCart_001..005`, `Roof Air Conditioner_001/002`, `Dry Roof Supplies_001..004`, `PalmTree_001/002` | | decor |
| `Markers.TopLoot` | (4262, 29.6, 5605) on the roof | tag `PlaceLoot`, `Index` 1 |
| `Markers.SuperMart_1` | (4330, 45, 5740) looking at the front | tag `CameraShot`, `Shot` "SuperMart_1" |

### `Map.Act1.Clinic` (a place, "Sunny Bay Clinic") — built by B-AI with Studio AI, 2026-12-10
Model `Workspace.Map.Act1.Clinic`, building centre about (3750, 27, 5612), 170 x 65 x 203 studs with the camera marker, **259 parts** (4 AI meshes: ambulance, palm ×3), anchored, no scripts, no terrain. `generate_scene`; B-AI deleted its GeneratedLayout script, unwrapped the ProceduralModels into plain Models, added a small floating landing at the sea line round the foot of the side stair. Two storeys on a plaza (dock top Y 19.7, ends up 6 under the sea after `Sink` 26, a drowned car park); ground floor (Y 20–45.5) about a quarter under, flat roof with helipad **Y 47**.
Tags: Model `Place` (`Title` "Sunny Bay Clinic", `Icon` "clinic", `Hidden` false, `Act` 1, `Facing` 0 = as built, entrance, canopy and landing at +Z).

| Piece | Where (workshop) | Notes for code |
|---|---|---|
| `Pharmacy` | (3750, ·, 5612), 86 x 64 x 90, white + light blue, red cross, "SUNNY BAY CLINIC" sign | loot (ACT1_PLACES `Loot`) |
| `Ambulance` | (3754, 25, 5675) under the front canopy, Y 20–31: roof + light bar above the water (AI mesh) | loot ("search the ambulance") |
| `stair-landing` | deck top Y 26.6 at (3805, ·, 5641–5669), the side stair (`roof-and-stair`) climbs from it to the roof | walkable, boat landing |
| `ClinicBoard` | on the landing at (3790, ·, 5666), faces +Z | the story clue (SurfaceGui "CLINIC CLOSED MARCH 14 · FIRST AID TENT → THE PIER · DEEPWELL FUN DAY (back by dark)") |
| `canopy`, `floating-dock`, `Entrance Bench_001`, `Dock Shuttle Stop_001`, `SeasidePalmTree_001/002/003` | | decor (plaza, bench, stop sign under water; palms stick out) |
| `Markers.TopLoot` | (3746, 48.6, 5605) on the helipad | tag `PlaceLoot`, `Index` 1 |
| `Markers.Clinic_1` | (3830, 60, 5770) looking at the front | tag `CameraShot`, `Shot` "Clinic_1" |

### `Map.Act1.FireStation` (a place, "Sunny Bay Fire Station", Station 1) — built by B-AI with Studio AI, 2026-12-10
Model `Workspace.Map.Act1.FireStation`, bounding-box centre about (3251, 31, 5636), 162 x 58 x 169 studs (the camera marker stretches it), **226 parts** (4 AI meshes: fire truck, hydrant, palm ×2), anchored, no scripts, **no terrain** (the generator laid terrain ground + water; B-AI cleared it). `generate_scene`; B-AI deleted its GeneratedLayout script, unwrapped the ProceduralModels into plain Models, raised the dock + side stair 4 studs so the dock sits at the sea line after `Sink` 9, cut the stair top to land on the roof. Two storeys; ground floor + apron under the sea line, flat roof **Y 34.2** (25 above the sea in play).
Tags: Model `Place` (`Title` "Sunny Bay Fire Station", `Icon` "fire", `Hidden` false, `Act` 1, `Facing` 0 = as built, bay doors and dock at +Z).

| Piece | Where (workshop) | Notes for code |
|---|---|---|
| `Firehouse` | (3249, ·, 5574), 81 x 45 x 46, red brick, 3 bay doors, roof siren | loot (ACT1_PLACES `Loot`) |
| `FireTruck` | (3247, 9, 5600), half out of the open middle bay (AI mesh) | loot ("search the truck") |
| `dock-stair` | floating dock top Y 10 along Z 5667 (X 3176–3324); stair at X 3298 from the dock (Z 5660) up to a landing at (3296, 34.2, 5582) next to the roof | walkable |
| `DispatchBoard` | on the dock at (3270, ·, 5664), board faces +Z | the story clue (SurfaceGui "STATION 1 · MARCH 14 · ALL UNITS → THE PIER · DEEPWELL FUN DAY (back by dark)") |
| `apron`, `flagpole`, `FireHydrant_001`, `PalmTree_001/002`, `Round Roof Siren_001`, `Dock Safety Notice_001` | | decor (apron, hydrant, notice end up under water) |
| `Markers.TopLoot` | (3240, 35.6, 5575) on the roof | tag `PlaceLoot`, `Index` 1 |
| `Markers.FireStation_1` | (3320, 60, 5720) looking at the front | tag `CameraShot`, `Shot` "FireStation_1" |

### `Map.Act1.Gardens` (a place, "Seabreeze Hotel", the rooftop garden) — built by B-AI with Studio AI, 2026-12-09
Model `Workspace.Map.Act1.Gardens`, bounding-box centre about (2750, 30, 5608), 188 x 70 x 163 studs (palms and the shed antenna stretch it), **389 parts** (32 AI meshes, 6 kinds: tomato ×8, sunflower ×8, corn ×10, palm ×4, watering can, pool float), anchored, no scripts, no terrain. `generate_scene`; B-AI deleted its GeneratedLayout script, unwrapped the ProceduralModels into plain Models and removed the inner rail of the second stair flight (it blocked the top landing). Three storeys, ground floor half under the sea line, flat roof **Y 32.6**.
Tags: Model `Place` (`Title` "Seabreeze Hotel", `Icon` "garden", `Hidden` false, `Act` 1, `Facing` 0 = as built, front and dock at +Z).

| Piece | Where (workshop) | Notes for code |
|---|---|---|
| `Hotel` | (2750, ·, 5593), 90 x 32 x 46, roof sign "SEABREEZE HOTEL" on the front edge | decor |
| `Outbuildings.Greenhouse` | roof, (2719, 37, 5580), 20 x 9 x 14, glass block walls | loot (ACT1_PLACES `Loot`) |
| `Outbuildings.GardenShed` | roof, (2780, 37, 5579), 13 x 9 x 13, block walls | loot; `RoseNote` (SurfaceGui) pinned on its +Z side |
| `Dock` | floating dock Y 0.5 along Z 5620; switchback stairs at X 2802/2813 from Z 5617 up to a landing at (2804, 32.3, 5613) next to the roof | walkable (walked dock → roof → prize in Play) |
| `RoofGarden` (Chalkboard "ROOFTOP ROOTS", rain barrels, lounge chair, string lights, Antenna), `Planters` ×6, `Plants`, `Palms`, `Floaters` (noodles, pool float) | | decor |
| `Markers.TopLoot` | (2750, 34, 5598) on the roof between the planters | tag `PlaceLoot`, `Index` 1 |
| `Markers.Gardens_1` | (2800, 55, 5680) looking at the roof | tag `CameraShot`, `Shot` "Gardens_1" |

### `Map.Act1.School` (a place, "Sunny Bay Elementary", the school) — built by B-AI with Studio AI, 2026-12-09
Model `Workspace.Map.Act1.School`, bounding-box centre about (2299, 21, 5599), 235 x 60 x 233 studs (palms stretch it), **475 parts** (9 AI meshes, 3 kinds: palm ×5, backpack ×3, slide), anchored, no scripts, no terrain. `generate_scene` came out at 762 parts: B-AI deleted the GeneratedLayout script, unwrapped the ProceduralModels into plain Models, swapped the gym's 144-triangle barrel roof for 5 metal panels, the bell's 128 triangles for 1 cylinder, and removed the hoop net (24). Two storeys; the ground floor is half under the sea line, flat roof **Y 29**.
Tags: Model `Place` (`Title` "Sunny Bay Elementary", `Icon` "school", `Hidden` false, `Act` 1, `Facing` 0 = as built, marquee sign at +Z).

| Piece | Where (workshop) | Notes for code |
|---|---|---|
| `Classrooms` | main brick block (2285, ·, 5568), 114 x 40 x 69 | loot (ACT1_PLACES `Loot`); `VolcanoPoster` (SurfaceGui) in an upper window |
| `Gym` | east (2372, ·, 5569), 56 x 36 x 64, barrel roof | loot |
| `Dock` | floating dock Y 0.6 along Z 5650; stairs at X 2220 from Z 5625 up to a landing at (2224, 28.8, 5535) next to the roof | walkable (walked to the roof in Play) |
| `Marquee` | (2290, 8.5, 5673), board faces +Z | the story clue (SurfaceGui "SUNNY BAY ELEMENTARY · NO SCHOOL MARCH 14 · FIELD TRIP: DEEPWELL FUN DAY AT THE PIER") |
| `BellTower`, `Flagpole` (roof), `Playground` (swings, slide, hoop), `Palms`, `Floaters` (backpacks) | | decor |
| `Markers.TopLoot` | (2300, 30.5, 5560) on the roof | tag `PlaceLoot`, `Index` 1 |
| `Markers.School_1` | (2335, 28, 5705) looking at the front | tag `CameraShot`, `Shot` "School_1" |

### `Map.Act1.Mall` (a place, "Sunny Bay Mall", the downtown mall) — built by B-AI with Studio AI, 2026-12-09
Model `Workspace.Map.Act1.Mall`, bounding-box centre about (1777, 17, 5625), 268 x 55 x 272 studs (the floaters stretch it), **389 parts** (7 AI meshes: 3 cars, 4 palms), anchored, no scripts, no terrain. `generate_scene` came out at 751 parts: B-AI deleted the GeneratedLayout script, unwrapped the ProceduralModels into plain Models, swapped the 266-part kiosk for a 13-part `DeepwellKiosk` and the carts/benches (34/12 parts) for 3-part ones. Two floors; the ground floor is under the sea line, flat roof car park top **Y 24–24.8**.
Tags: Model `Place` (`Title` "Sunny Bay Mall", `Icon` "mall", `Hidden` false, `Act` 1, `Facing` 0 = as built, "SUNNY BAY MALL" sign at +Z).

| Piece | Where (workshop) | Notes for code |
|---|---|---|
| `Gallery` | (1800, ·, 5575), 137 x 49 x 131, glass dome on the roof | the middle block, decor |
| `FoodCourt` | west wing (1711, ·, 5559) | loot (ACT1_PLACES `Loot`) |
| `DeptStore` | east wing (1889, ·, 5559) | loot |
| `LoadingDock` | floating dock Y 0.7 at Z 5688..5702, X 1800..1880; stairs at X 1889..1897 up to the roof (Z 5630) | walkable; parapet cut open at the stair top |
| `DeepwellKiosk` | (1820, 1.2, 5695) on the dock, board faces +Z | the story clue (SurfaceGui "DEEPWELL HOMES · LIFE BEHIND THE WALL · NOW SELLING") |
| `ClosedSign` | (1770, 7, 5630) on the front glass | "CLOSED FOR FUN DAY" |
| `Roof` (3 cars, 4 palm planters, 4 lights), `ParkingLines`, `EntranceBench`, `FoodCourtTrim`, `Floaters` (3 carts, 2 benches, no collide) | | decor |
| `Markers.TopLoot` | (1800, 26, 5540) on the roof car park | tag `PlaceLoot`, `Index` 1 |
| `Markers.Mall_1` | (1830, 40, 5760) looking at the front | tag `CameraShot`, `Shot` "Mall_1" |
| `NeonSign` (optional, not built yet) | any small Part in the front car park, under the water | **Neon's lair** (NeonService): only its X/Z is read (from the place centre, like `SalSpot`); the code builds the sunken sign, switch box, burst pipe (tag `AirVent`) and cart on the sea floor there. Without it the lair goes `NEON.FromPlace` (40) studs past the mall's edge on the side facing the raft. Keep the spot clear of the mall's walls, about 60 studs round |

### `Map.Act1.BusYard` (a place, "Sunny Bay Bus Yard", the school bus depot) — built by B-AI with Studio AI, 2026-12-09
Model `Workspace.Map.Act1.BusYard`, bounding-box centre about (1400, 9, 5600), 200 x 39 x 200 studs, **251 parts** (9 AI meshes), anchored, no scripts, no terrain. `generate_scene` came out at 1618 parts: B-AI deleted the GeneratedLayout script, unwrapped the ProceduralModels into plain Models, removed the 744 chain-link wires of the fence (posts + rails stay), and swapped 4 cones (129 parts each) and the stop sign (130) for 4-part cones and a 2-part sign. Yard floor = asphalt slab at Y −5.5 (under the sea line).
Tags: Model `Place` (`Title` "Sunny Bay Bus Yard", `Icon` "bus", `Hidden` false, `Act` 1, `Facing` 0 = as built, depot sign at +Z).

| Piece | Where (workshop) | Notes for code |
|---|---|---|
| `Garage` | (1384, ·, 5534), 3 open bays, flat roof top Y 10; stairs on its east side (X 1421) from the water to the roof | loot (ACT1_PLACES `Loot`); walkable roof |
| `Office` | (1466, ·, 5535), 24 x 13 x 22 | loot |
| `Buses.Bus_1..6` | 2 rows of 3 at Z 5590 / 5627, X 1348..1396; roofs Y ≈ 6.7 | AI meshes, collide: hop across the roofs |
| `Markers.TopLoot` | (1380, 11, 5535) on the garage roof | tag `PlaceLoot`, `Index` 1 |
| `Markers.GatorPuddles` | box over the bus rows, Y −10..0 | tag `HunterZone` |
| `Markers.BusYard_1` | (1430, 28, 5700) looking at the buses | tag `CameraShot`, `Shot` "BusYard_1" |
| `RouteBoard` (+ `RouteBoardLeg`) | (1484, 5.5, 5552) by the office | the story clue (SurfaceGui text) |
| `DepotSign`, `FuelIsland`, `Fence`, `Hoop`, `YardFloor`, `Floaters` (backpacks, lunchboxes, cones, stop sign) | around the yard | decor |

**Big Yellow's back lot (code-built, a/big-yellow 2026-12-13):** BigYellowService builds `workspace.BigYellows.<raft>.Lot`
next to each crew's Bus Yard (raft side, `Config.BIG_YELLOW` LotHalf / FromPlace / LotRise): asphalt slab, curbs,
overflow spaces 5-8 with space 7 empty and two drag marks to Bus 7, puddles, the "BUS LOT B" booth with the dispatch
whiteboard (Read prompt), the tried-on shells (trash can, car door, kiddie pool) with crab tracks, two yard lights. Nothing
in the shared place; the boss model is `workspace.BigYellows.<raft>.BigYellow` (tag `BossBar`, `Belly` tag `BossWeakSpot`).

### `Map.Act1.Pier` (a place, "Sunny Bay Pier", the ferris-wheel pier) — built by B-AI with Studio AI, 2026-12-09
Model `Workspace.Map.Act1.Pier`, bounding-box centre about (900, 40, 5595), 230 x 110 x 231 studs, **681 parts** (26 AI meshes), anchored, no scripts, no terrain. `generate_scene` came out at 1471 parts: B-AI deleted the GeneratedLayout script, unwrapped the ProceduralModels into plain Models (so nothing regenerates), merged the 110 deck planks into 2 WoodPlanks slabs, swapped the 4 palm planters (98 parts each) for one pot each, kept 2 of 4 light strings. Then the 226-part block ferris wheel + 8 gondolas were swapped for one Studio AI mesh `FerrisWheel.body.WheelMesh` (~9000 tris, 87 tall, collides).
A T-shaped fun pier on stilts, deck top **Y 7.9** above the sea; entrance arch at +Z ("SUNNY BAY PIER" SurfaceGui on both sides), the wheel at the −Z end on the cross-arm. Story clue (story.md "Place clues"): the faded `FunDayBanner` "DEEPWELL FAMILY FUN DAY · MARCH 14" between the light poles at Z 5648.
Tags: Model `Place` (`Title` "Sunny Bay Pier", `Icon` "ferris", `Hidden` false, `Act` 1).

| Piece | Where (workshop) | Notes for code |
|---|---|---|
| `Deck` | T: stem X 854..946, Z ≈ 5490..5710; cross-arm X 790..1010 around Z 5520; top Y 7.9 | walkable, railings 3 high |
| `FerrisWheel` | centre (900, ·, 5518), faces +Z, base on the deck | look + collide (one mesh) |
| `ServiceLadder` | 3 `Step`s (Z 5546..5556, tops 11.4 / 14.8 / 18.3) → `Ladder` TrussPart (900, 18..78, 5537.5) → `Catwalk` (top Y 77.8, Z 5524..5539) with rails | the climb to the top (tested: deck → steps → truss → catwalk) |
| `Markers.TopLoot` | (900, 79, 5526) on the catwalk | tag `PlaceLoot`, `Index` 1: the prize at the top |
| `Markers.GatorShade` | box under the whole deck, Y −10..0 | tag `HunterZone` (gators like the shade under the stilts) |
| `Markers.Pier_1` | (930, 30, 5705) looking at the wheel | tag `CameraShot`, `Shot` "Pier_1" |
| `RingGame`, `PrizeGame`, `TicketBooth`, `SnackShack`, `Prizes`, `Benches`, `Palms`, `LightPoles`, `StringLights`, `Lifebuoys`, `WheelSign`, `FunDayBanner` | along the stem | decor (StringLights: 4 PointLights) |

### `Map.Act1.WaterPark` (a place, "Splash Cove") — made by Studio AI for A-AI, 2026-12-09
Model `Workspace.Map.Act1.WaterPark`, centre about (400, 26, 5605), ~180 x 52 x 190 studs, 422 parts (9 AI meshes), anchored, no scripts, no terrain. `generate_scene`; A-AI deleted its GeneratedLayout script, cleared terrain, Smooth surfaces. Pieces: slide tower with a stand-on top deck and tipping bucket, orange and blue twisting slides, entrance arch, lifeguard chair, umbrellas and loungers, flamingo and donut floats, snack hut roof, boardwalk. Tags: `Place` (`Title` "Splash Cove", `Icon` "slide", `Hidden` false, `Act` 1).

### `Map.Act1.MiniGolf` (a place, "Gator Golf") — made by Studio AI for A-AI, 2026-12-09
Model `Workspace.Map.Act1.MiniGolf`, centre about (-450, 22, 5600), ~180 x 45 x 190 studs, 580 parts after trimming (came out at 1482: A-AI removed a 694-part lighthouse and 4 of 8 tiki torches), 12 AI meshes, anchored, no scripts, no terrain. Pieces: boardwalk paths between green islands, giant friendly gator mascot, fake volcano, pirate-ship hole, windmill, ticket booth roof, giant golf club, palm trees, tiki torches. Tags: `Place` (`Title` "Gator Golf", `Icon` "golf", `Hidden` false, `Act` 1).

### `Map.Act1.GasStation` (a place, "Sunny Bay Gas") — made by Studio AI for A-AI, 2026-12-09
Model `Workspace.Map.Act1.GasStation`, centre about (0, 10, 5612), 211 x 39 x 164 studs, 105 parts (6 AI meshes), anchored, no scripts, no terrain. Made with `generate_scene` (brother A: "let it do whatever it needs"); A-AI deleted the scene script it left, cleared the terrain water and sand it painted, made surfaces Smooth, warmed the store colours and added the SUNNY BAY GAS sign text. Pieces: canopy on 4 poles, 3 pumps, flooded convenience store with a stand-on roof and stairs, ice machine, 2 palm trees, GATOR CROSSING sign, floating tyres, beach ball, cooler, half-sunk pickup cab. Tags: Model `Place` (`Title` = "Sunny Bay Gas", `Icon` = "fuel", `Hidden` = false, `Act` = 1). Not placed by code yet (needs the fixed-deck places layout).

### `Map.Act1.Stadium` (landmark, Boss1 — Shellback, the scoreboard crab) — built by B-AI 2026-12-09, crab look added the same day
Model `Workspace.Map.Act1.Stadium.Stadium`, centre (0, 0, 6000), 432 parts, nothing collides. Studio AI art pass (2026-12-09): `Shellback.CrabBody` (MeshPart: body + 6 legs + mouth; replaces Body/Belly/Mouth/Fang/Mandible/Leg/LegKnee) and `Arms.Arm2.ClawMesh` (MeshPart; replaces ClawPalm/ClawFinger/ClawTip/ClawTooth); both look only, CanQuery off. Detail pass (2026-12-10): `Shellback.CrabBodyHD` (18000-tri MeshPart, 90 × 48 × 65 at (0, 12, 6098), look only, CanQuery off) is the body now; `CrabBody` kept at Transparency 1. 433 parts.
Tags: Model `Landmark` (`Act` = 1, `BossId` = "Boss1"); `Anchor` = PrimaryPart + `MapAnchor`.
All offsets below are from the `Anchor` (raft core). The bowl's long axis is Z; the scoreboard stands at the +Z end.

| Piece | Where (from Anchor) | Notes for the boss code |
|---|---|---|
| `Bleachers` | elliptical tiers, inner X ±60 / Z ±95, outer X ±96 / Z ±131; gap at +Z, collapsed bit at −X (`Rubble`) | lower 3 tiers green-stained (old water line) |
| `Scoreboard` | panel centre (0, 26, 114), 72 × 34 | = the front of the crab's shell (rim orange-red). `Screen` has a SurfaceGui with TextLabels `HomeScore` / `GuestScore` ("00": flicker them) |
| `Shellback` (Model, look only) | body (0, 4, 100) 72 × 26 × 44; shell domes behind the board from (0, 24, 153) | crab body, belly, mouth + fangs, mandibles, 6 walking legs, 2 `EyeStalk`, barnacles. **`Shellback.Eye`** (Neon + SpotLight) at (−16, 43, 82) = left floodlight eye, still the first `Eye` found by name (stare beam origin); `EyeLens` = right eye (look only). `CrewBadge` (yellow "DEEPWELL CREW", (−30, 40, 112)) = the story clue: code may float it up when the boss sinks |
| `Arms.Arm1..3` | Shoulders at (−18 / 0 / 18, 3, 104), raised 10° toward the raft. **Arm2 = the huge claw** (`Pole` + `Forearm` up to the joint, then `ClawPalm` + two `ClawFinger`s; reach ≈ 126); Arm1/3 = smaller claw legs (reach ≈ 98) | each arm is a Model, PrimaryPart `Shoulder`: slam = pivot about the Shoulder's X axis until the pole lies flat toward −Z; its `FuseBox` then lands ≈ 25 studs from the core |
| `FuseBox` (in each arm) | 79 studs up the arm | = the **soft pink claw joint** (Ball). Tag `BossWeakSpot`, `Index` 1/2/3 (= Arm i), CanQuery on; `FuseGlow` = the ring around the joint: make it Neon/bright when the weak spot opens |
| `BossSpawns` | (−42, 0, 28), (42, 0, 28), (0, 0, −62) | tag `BossSpawn` (Halftime mimics) |
| `CameraShots` | `Boss1_1` (0, 34, −118) wide · `Boss1_2` (−20, 22, 58) up at the board · `Boss1_3` (14, 6, −14) low from the deck | tag `CameraShot`, attribute `Shot`; all look at the scoreboard (0, 30, 114) |
| `Decor` | goal post (0, ·, −82), floodlight towers (±82, ·, −100), press box (0, 20, −140) | none |

### `Map.Act1.Harbor` (Act I harbor, the save stop) — built by B-AI 2026-12-09
Model `Workspace.Map.Act1.Harbor.Harbor`, workshop centre (400, 0, 6000), 373 parts (139 collide: the walkable decks, roof, shacks).
Art pass 11 (2026-12-09): `Props` Crate/Drum/Rowboat, `Fittings` Tire and `Buoys` BuoyMesh are Studio AI MeshParts (look-only, no collide, no tags).
A survivors' marina on the roof of a drowned supermarket ("FRESHMART"). The raft sits in a U-shaped slip; the
area within **±52 studs of the Anchor (X and Z, Y −7..7) is empty** (raft max radius = 12 cells × 4 = 48 studs).
Tags: Model `Harbor` (`Act` = 1); `Anchor` = PrimaryPart + `MapAnchor`. Offsets from the `Anchor` (raft core); +Z = the quay.

| Piece | Where (from Anchor) | Notes for code |
|---|---|---|
| `Docks` | finger piers X ±54..±66, Z −48..57; quay X −66..66, Z 57..71; plank tops Y 0.8 | walkable (CanCollide); players can step off the raft onto them |
| `HarborDock` | (0, 1, 57.6), 44 × 0.5 × 1.2, yellow bumper beam on the quay edge | tag `HarborDock`, CanQuery on: the spot the raft "docks" against |
| `Roof` | roof deck X ±115, Z 71..141, top Y 1.5; ramp at (0, 1, 73) | walkable; `StoreSign` "FRESHMART" faces the raft from Z 141 |
| `Shacks` (5), `Market` (4 stalls) | on the roof, Z 82..134 | shacks collide; Neon windows |
| `HarborLights` | 15 lantern poles (`Lantern` Neon + PointLight) along piers and quay | story.md: "the harbor lights come on" after the boss: code may set `Lantern` PointLights off until then |
| `RadioMast` | (100, ·, 112), 58 tall, red Neon `Beacon` on top | Juno's relay (story); no code yet |
| `WelcomeSign` | (0, 10.5, 70) "SAFE HARBOR" | `Board.SurfaceGui.Text` can be changed by code |
| `Buoys` | (±58, 0, −62), (±70, 0, −100): red at −X, green at +X | mark the slip mouth ("red right returning" seen from the raft facing the quay) |
| `SafeZone` | box centre (0, 30, 40), 260 × 80 × 240, invisible, CanQuery off | tag `SafeZone`: raids skip players inside |
| `CameraShots` | `Harbor1_1` (−40, 30, −90) wide from behind the raft at the quay · `Harbor1_2` (30, 8, 40) low, looking back at the raft | tag `CameraShot`, attribute `Shot`; for the harbor arrival / `ActII` cutscene |

### `Map.Act1.Suburbs` (Act I drifting scenery) — built by B-AI 2026-12-09
Folder `Workspace.Map.Act1.Suburbs`, workshop around (−500, 0, 6000), **11 Models, 115 parts**, nothing collides (CanCollide/CanTouch/CanQuery off, all anchored).
Each Model: tag `MapScenery`, attributes `Act` = 1, `Weight`, `Side`; PrimaryPart `Root` (invisible 1-stud part at sea level, Y 0): pivot that.
The town is "Oakhaven" (water tower, school sign).

| Model | Weight | Side | Parts | Size (X×Y×Z) | What |
|---|---|---|---|---|---|
| `RoofSmall` | 3 | Any | 7 | 24×10×18 | one-storey house roof just above water, chimney, dish |
| `RoofTwo` | 2 | Near | 12 | 27×16×21 | two-storey house, top-floor windows, blue tarp on the roof |
| `WaterTower` | 1 | Far | 15 | 22×49×22 | rusty legs, tank with "OAKHAVEN" |
| `School` | 1 | Far | 16 | 62×28×28 | flat roof, "OAKHAVEN ELEMENTARY" sign, flagpole, hoop |
| `CarRoofs` | 2 | Near | 8 | 22×3×15 | two car roofs, suitcase on a roof rack |
| `Treetops` | 3 | Any | 10 | 26×12×21 | four canopies + one dead tree |
| `FenceLine` | 2 | Near | 16 | 28×4×5 | picket fence (some leaning), mailbox, floating bin |
| `StreetCorner` | 2 | Near | 7 | 11×16×5 | stop sign + street lamp |
| `Playground` | 1 | Near | 9 | 20×8×12 | slide tower + swing frame |
| `GasCanopy` | 1 | Any | 8 | 38×22×16 | gas-station canopy, price board "FUEL $---" |
| `Islet` | 2 | Far | 7 | 36×21×36 | small grassy hilltop, tree, bench |

`Side`: "Near" = close to the lane (but ≥ `SCENERY_LANE_CLEAR`), "Far" = well out, "Any" = either; the spawner picks exact distances.
Code kit (Fill the world, B-AI): `src/client/SceneryKit.luau` adds placeholder pieces with `Act` = 0 (every Act) and a fourth `Side` "Edge" (small clutter `SCENERY_EDGE_MIN..MAX` studs off the lane); map templates and kit pieces mix by `Weight`. Parts named `Lamp` / `Blink` with a PointLight glow / blink at night.

### `Map.Act1.Suburbs.FinPool` (biome boss Fin, story.md §4b) — built by B-AI 2026-12-09
Model `Workspace.Map.Act1.Suburbs.FinPool`, workshop centre (−500, 0, 6420), **186 parts** (7 collide: pool rim, two wooden patios, diving board), 0 scripts/decals, 4 PointLights. Studio AI art pass (2026-12-09): `Fin.SharkMesh` (MeshPart: body, fins, tail, smile; replaces Belly/Head/Snout/Chin/Mouth/Tooth/Dorsal/DorsalNick/Tail*/Pectoral); look only, CanQuery off.
A flooded backyard in Oakhaven: a glowing turquoise pool with white coping, a house roof behind it, broken white
pickets, slide, diving board, lifeguard chair with a red flag, umbrella, a giant pink flamingo float and a donut ring.
Signature props: the **glowing pool**, the **flamingo float**, the **lifeguard flag** (far-visible: flag pole 26, slide 15, flamingo 13, roof 16 studs).
**Not `MapScenery`**: the scenery spawner ignores it; the biome-boss code places it (e.g. `MapService.GetTemplate("BiomeBoss", 1)`).
**Used by FinService (2026-12-11):** one copy per crew raft at Config.FIN Bearing/Distance from that crew's town, the
pool water at the sea line (`Markers.BossSpawn` = pool centre; the biggest part named "Water" = pool size). The copy's
tags are removed and its static `Fin` model is deleted: a swimming Fin (server hit box + client jointed look) replaces
it. A Model named like "Flamingo" becomes the float he shoves (else a Studio AI flamingo is added). Without the
template a small code-built pool is used.
Tags: Model `BiomeBoss` (attributes `Boss` = "Fin", `Act` = 1, `Biome` = "Suburbs", `Jobs` = 1); `Anchor` = PrimaryPart + `MapAnchor` (= the raft core). Offsets from the `Anchor`; +Z = toward the house.

| Piece | Where (from Anchor) | Notes for code |
|---|---|---|
| `Pool` | water X ±32, Z 70..110, surface Y 0.4 (`Water`, Glass, see-through); floor Y −10 | 3 `PoolLight` (turquoise PointLights) on the front wall |
| `Rim` | `Coping` ring X ±38, Z 64..116, top Y 0.9; `Patio` X −54..−38 and 38..54 | walkable (CanCollide) |
| `Fin` (Model, look only) | PrimaryPart `Body` at (0, −1, 94) (invisible now, keeps the PointLight), facing the raft (−Z), ≈ 39 long | `SharkMesh` (AI mesh: body, dorsal fin top ≈ Y 11, side fins, tail, smile), googly `EyeWhite`/`Pupil` + `Brow` on the sides of the head, `Lifebuoy` stuck round its waist, Neon `HollowSpot`s, barnacles, PointLight on `Body`. Swim = pivot the Model (e.g. circle the pool, radius ≈ 12) |
| `Fin.Gill` | left side (−X), (−5.4, −0.2, 90) | **weak spot**: soft pink Ball, tag `BossWeakSpot`, `Index` = 1, CanQuery on. `GillR` = right side, look only. `GillGlow` = 6 Neon pink stripes: make them brighter when the weak spot opens |
| `Markers.BossSpawn` | (0, 0, 90) pool centre | tag `BossSpawn` |
| `Markers.Fin_1` / `Fin_2` | `Fin_1` (−30, 26, 20) high wide · `Fin_2` (14, 4, 64) low at the pool edge | tag `CameraShot`, attribute `Shot`; both look at the shark |
| `LifeguardChair` | (−47, ·, 67), flag pole (−54, ·, 64) | `SignBoard` SurfaceGui text "NO SWIMMING! SHARK IN POOL" faces the raft |
| `DivingBoard`, `Slide`, `Umbrella`, `House`, `Fence`, `Floats` | −X end, +X end, (46, ·, 106), Z 135..160, X ±64, in the pool | decor |

### `Map.Lobby.Dock` (the lobby "The Dock", design.md §4b) — built by B-AI 2026-12-09
Model `Workspace.Map.Lobby.Dock`, workshop centre (0, 0, −6000), **394 parts** (93 collide: decks, roof, breakwaters, posts, shacks, props), 0 scripts/decals, 14 PointLights.
A survivors' marina on the roof of a drowned mall, golden-hour palette (coral, sunny yellow, mint, turquoise; warm wood).
Signature props: the striped **PLAY arch** at the harbor mouth, Juno's **radio tower**, the **THE DOCK** sign + bunting.
Tags: Model `Lobby`; `Anchor` = PrimaryPart + `MapAnchor`. Offsets from the `Anchor`; +Z = the roof (land), −Z = the harbor mouth (sea).
Like every `Workspace.Map` piece it is moved to `ReplicatedStorage.MapTemplates` at server start: lobby code clones it (`MapService.PlaceAt` or a fixed spot) and pivots the `Anchor`.

| Piece | Where (from Anchor) | Notes for code |
|---|---|---|
| `Slips.Slip1..6` | slip centres X = −100, −60, −20, 20, 60, 100 | each: `Core` (tag `LobbySlip`, `Index`) at (x, 0, 18); `SpawnMat` (tag `LobbySpawn`) at (x, 0.9, 50); `SignBoard` (tag `LobbySign`) at (x, 12.5, 42) in the slip colour; 2 `Bollard`s + 2 `MooringRope`s (look only) |
| `Docks` | quay X ±140, Z 40..60, top Y 0.8; 7 finger piers X = −120..120 step 40, Z −4..40 | walkable. A slip is 36 studs wide between fingers: fine for starter rafts (3×3 = 12 studs); a bigger raft would overlap the fingers (lobby rafts are fresh, design.md §4b) |
| `Roof` | roof deck X ±138, Z 62..158, top Y 1.9; `Step` at Z 59 (top Y 1.35) | walkable; parapet on 3 sides |
| `PlayArch` | towers at X ±34, Z −105; `PlayBoard` (0, 13.8, −105): "PLAY" faces the slips, "WELCOME BACK" faces the sea; mouth gap X ±30 | `LobbyExit` at (0, 0, −150); `Lamp`s Neon + PointLight |
| `Breakwater` | walls X ±150 (Z −110..60) and Z −105 (X ±34..±150) | collide; boxes the basin in |
| `Buoys` | red at −X, green at +X: (±44, 0, −128), (±52, 0, −165) | "red right returning" seen from a raft coming in |
| `RadioTower` | mast (110, ·, 130), hut "JUNO'S RADIO" + `RadioBox` (100, 3, 126) | tag `LobbyRadio`; copy of the Act I harbor mast |
| `LogBoard` | `Board` (−70, 11, 75.5) facing the quay | tag `LobbyBoard` |
| `ShopBooth` | (70, ·, 78) | tag `LobbyShop` |
| `DockSign` | (0, 16, 151) "THE DOCK / every crew ties up here" | SurfaceGui text |
| `Shacks` (3), `Market` | roof, Z 84..134 | copies of the Act I harbor pieces |
| `DockLights`, `Bunting`, `Props` | finger tips, roof front, quay | look only (crates/barrels collide) |
| `SafeZone` | box centre (0, 30, 10), 340 × 80 × 300, invisible | tag `SafeZone` |
| `CameraShots` | `Lobby_1` (0, 45, −175) wide from the sea · `Lobby_2` (60, 12, −150) at the arch for the sail-out · `Lobby_3` (0, 8, 46) quay → arch | tag `CameraShot`, attribute `Shot` |

### `Map.Act1.Wreck` (treasure wreck *Lucky Gull* + guard Big Lid, story.md §4b) — built by B-AI 2026-12-09
Model `Workspace.Map.Act1.Wreck.LuckyGull`, workshop centre (500, 0, 6420), **157 parts** (8 collide: hull, deck, bow, wheelhouse, roof), 0 scripts/decals, 6 PointLights. Art pass 9 (2026-12-09): the hull look is one AI mesh `Hull.HullMesh` (no collision); the old block `Bottom`/`Band`/`NameStripe`/`Bow`/`BowDeck`/`Transom`/`Deck` are invisible but still collide (players walk on them as before); `DeckLook` is the visible deck (no collision), `NamePlate` carries the "LUCKY GULL" name; barnacles removed.
A Deepwell crew boat half-sunk and tilted toward the raft, bow under water, stern up; "LUCKY GULL" on the hull; open hold
with gold piles and coins spilling over the side; wheelhouse with the clue board; orange stern gantry with a torn net;
floating barrels, crates and an orange warning buoy with a yellow flag and lamp around it.
**Not `MapScenery`**: the scenery spawner ignores it; the wreck code places it (e.g. `MapService.GetTemplate("TreasureWreck", 1)`).
Tags: Model `TreasureWreck` (attributes `Act` = 1, `Guard` = "BigLid", `Name` = "Lucky Gull"); `Anchor` = PrimaryPart + `MapAnchor` (= the raft core). Offsets from the `Anchor`; +Z = toward the wreck.

| Piece | Where (from Anchor) | Notes for code |
|---|---|---|
| `Hull`, `Wheelhouse`, `Railing`, `Gantry` | boat centre ≈ (0, 2, 100), ≈ 70 long along X, deck Y ≈ −1 (bow) .. 12 (stern) | tilted 14° toward the raft + 9° stern up; hull/deck walkable |
| `BigLid` (Model, look only) | PrimaryPart `Body` at (14, 11, 97), faces the raft (−Z), ≈ 12 wide × 13 tall with the lid open | door-tall chest mimic: `ChestMesh` (AI mesh wood-and-gold chest, look only; `Body` is now invisible), `Mouth` (Neon purple + PointLight), teeth, `Tongue`, 4 stubby `Leg`s, barnacles. Sub-Model `Lid` (PrimaryPart `LidTop`, invisible; `LidMesh` = the lid look) hinged at the back top edge of `Body`, open 35°: snap = rotate `Lid` about that edge |
| `BigLid.Keyhole` | (14, 10, 92), front of the chest | **weak spot**: Neon purple, tag `BossWeakSpot`, `Index` = 1, CanQuery on (`KeyholeTop` = round top, look only) |
| `Markers.BossSpawn` | (14, 11, 97) = Big Lid | tag `BossSpawn` |
| `Markers.WreckLoot1..3` | (2, 6, 99), (4, 5, 94), (1, 4, 90) | tag `WreckLoot`, `Index` 1–3: the gold piles (each has a `Sparkle` light; the piles are `Gold.PileMesh` AI coin heaps, look only) |
| `Markers.Wreck_1` / `Wreck_2` | `Wreck_1` (−45, 30, 30) high wide · `Wreck_2` (8, 7, 79) low, facing Big Lid | tag `CameraShot`, attribute `Shot` |
| `Wheelhouse.LogBoard` | (−15, 5, 92) | SurfaceGui text "RIG SAID DON'T STOP. SOMETHING KNOCKING ON THE HULL." (story clue) |
| `Debris` | barrels/crates 40..92 ahead, `WarnBuoy` (−26, 1, 56) | floating decor at sea level (y ≈ 0); bob them if you like |
- In play (A-AI 2026-12-11, `BigLidService`): one clone per crew raft at Config `BIG_LID.Bearing/Distance` from its town, turned round the old chest so the bow side faces the town; the template's `BigLid` model is removed and the fight's own Big Lid (jointed look, BigLid.client) sits on `BigLid.Body`'s spot; the gold = `WreckLoot` markers. The clone's tags are stripped. No template (test place) = a small code-built deck.
- Act I Harbor art pass 12 (2026-12-09, B-AI): `Harbor.Market.Fish`/`Goods` are look-only MeshParts; `Harbor.Roof.ACUnit` ×4 and `Harbor.Props.WaterTank` ×2 are now invisible collision blocks under look-only `ACMesh` / `WaterTankMesh`; the `Roof.Fan` parts are gone. No tags or attributes changed.
- Act I Harbor art pass 13 (2026-12-09, B-AI): `Harbor.Fittings.Bollard` ×12 and `Harbor.Props.Flag` are look-only MeshParts; each `Harbor.Shacks.ShackN.Body` is now an invisible collision block under a look-only `ShackMesh`; awnings at y 8.7. No tags or attributes changed.

## 9. Town plan: where each place sits around the deck (brother A, 2026-12-09: "makes sense, the placement as well")
The deck stays in one place (design.md §3b.14), so the places are laid out around it like a real town. The code that
places them (task "Fun places everywhere") reads this table (copied into Config as `ACT1_PLACES`): each place's Model
is moved so its centre sits at that bearing and distance from the deck, at the sea line. Workshop spots in §8 don't
matter for play. New places get a row here first (art-style.md rule 14).

**Act I, Sunny Bay.** The deck floats over the old public beach, at the bottom of Main Street. North = inland (the
town, higher ground), south = the open Gulf, east = the marina side, west = the old Beach Road.

A-AI 2026-12-10: the game multiplies every Distance below by `Config.MAP_SPREAD` (1.35) for runs of up to 25 players, so in play the gas station is 270 studs out and the mall 1080.
a/map-wide 2026-12-11: `MAP_SPREAD` is now 1.35 x `MAP_WIDE.Extra` (1.25) = 1.69, so in play the gas station is 338 studs out, the mall 1350 and the rig 1688 (see §10).

| Place (Model) | Bearing (0 = north) | Distance | Why it is there | Water line | Clue that fits (write in story.md first) |
|---|---|---|---|---|---|
| Sunny Bay Gas (`GasStation`) | 0 (N) | 200 (near) | On Coastal Highway right behind the beach: the first stop out of town | street level: half-sunk | pump screens still flash "EVACUATE"; a dated evacuation flyer on the store door |
| Splash Cove (`WaterPark`) | 75 (E) | 230 (near) | On the beach pier east of the beach | raised boardwalk on stilts: stands above | the lifeguard's logbook on the tower, last day's entry |
| Gator Golf (`MiniGolf`) | 285 (W) | 230 (near) | On the beach pier west, at the end of Beach Road | raised boardwalk on stilts: stands above | a kid's scorecard with a note on the back; the real gators (`HunterZone`) live in its warm ponds |
| Suburbs (`Suburbs`) | 320 (NW) | 450 (mid) | The houses behind the highway | roofs and upper floors above | a fridge note / missing-person poster |
| Stadium (`Stadium`) | 30 (NE) | 520 (mid) | Edge of town, the tallest thing: seen from the deck all the time | top rows above | the big screen's last emergency alert |
| Harbor (`Harbor`) | 95 (E) | 550 (mid) | The marina past Splash Cove, along the same shore | docks at the water line | the harbour master's radio log |
| Treasure wreck (`Wreck`) | 180 (S) | 750 (far) | A ship that went down off the coast in the storm | hull mostly under; dive spot | the ship's last log page |
| Sunny Bay Pier (`Pier`) | 135 (SE) | 400 (mid) | The old fun pier at the east end of the beach, past Splash Cove toward the Gulf | on stilts: deck at 7.9, stands above | the "DEEPWELL FAMILY FUN DAY · MARCH 14" banner; the stuck top car (prize at the top) |
| Seashell Apartments (`PalmettoCourts`) | 170 (S) | 300 (mid) | The low canal side of town: four apartment blocks, a corner store, a garage-roof basketball court; roofs joined by plank bridges; "WE STAYED", "HELP", "WATER?" painted on the roofs. Apartment boss Big Sal on the tallest roof | roofs 5-13 above the water; ramps from the water at the store front and the west block | the aid-drop list Big Sal gives you |
| Sunny Bay Bus Yard (`BusYard`) | 300 (WNW) | 700 (far) | The school district's bus depot behind the school, past Palm Street (300, not 315, so the houses at 320 don't hide it) | low: buses half-sunk, garage roof above | the route board "MARCH 14 · ALL BUSES → PIER · DEEPWELL FUN DAY" by the office |
| Sunny Bay Mall (`Mall`) | 10 (N) | 800 (far) | Downtown, the tallest thing on the north side; 10 not 0 so the gas station doesn't stand in front of it | ground floor under, upper floor + roof car park above | the "DEEPWELL HOMES · LIFE BEHIND THE WALL" sales kiosk on the dock; "CLOSED FOR FUN DAY" on the doors |
| Sunny Bay Elementary (`School`) | 345 (NNW) | 660 (far) | Up the hill between Palm Street and downtown; the bus yard is its depot | ground floor half under, classrooms + flat roof above | the marquee "NO SCHOOL MARCH 14 · FIELD TRIP: DEEPWELL FUN DAY AT THE PIER"; Mia's volcano poster |
| Seabreeze Hotel (`Gardens`) | 245 (WSW) | 450 (mid) | A beach hotel on Beach Road, on past Gator Golf (route MiniGolf → Gardens, boardwalk); the open west side had nothing in view | ground floor half under, two floors + roof garden above | Rose's note on the shed: "Gone after the aid boats to the wall … — Rose & the cats" (her drifter raft, *Grandma's Porch*, carries the seed packet) |
| Sunny Bay Fire Station (`FireStation`) | 55 (NE) | 380 (mid) | Station 1 on Coastal Highway east, inland of Splash Cove; the NE gap between Splash Cove (75) and the Stadium (30) had nothing in view | ground floor + truck half under, roof 25 above | the dispatch whiteboard on the dock: "STATION 1 · MARCH 14 · ALL UNITS → THE PIER · DEEPWELL FUN DAY" |
| Sunny Bay Clinic (`Clinic`) | 205 (SSW) | 480 (mid) | By the canal, on past Seashell Apartments (route PalmettoCourts → Clinic, street lights); the SSW gap between Seashell Apartments (170) and the Seabreeze Hotel (245) had nothing in view | car park + a quarter of the ground floor under, helipad roof 21 above | the notice board on the stair landing: "CLINIC CLOSED MARCH 14 · FIRST AID TENT → THE PIER · DEEPWELL FUN DAY" |
| Sunny Bay SuperMart (`SuperMart`) | 105 (ESE) | 430 (mid) | On Ocean Drive, on from Splash Cove (route WaterPark → SuperMart, street lights); the ESE gap between Splash Cove (75) and the Pier (135) had nothing in view | car park + the bottom of the shop windows under, roof 20 above | the sign board on the ladder landing: "CLOSED MARCH 14 · FREE ICE POPS → THE PIER · DEEPWELL FUN DAY" |
| Deepwell Rig 7 (`DeepwellRig`) | 195 (S) | 1000 (far) | Out in the open Gulf, the rig in the opening movie; past the wreck | legs in the sea, deck 22 above | the control room's last log "DO NOT RADIO THE TOWN" (A-AI 2026-12-11, tools/build-farplaces.luau, workshop (5300, 0, 5600)) |
| Sunny Bay Causeway (`Causeway`) | 88 (E) | 950 (far) | The highway bridge east to the mainland, on past the SuperMart (route SuperMart → Causeway) | road 6 above, one span fallen into the sea | "BRIDGE CLOSED · DEEPWELL TRUCKS ONLY"; the stuck pump truck (workshop (5800, 0, 5600)) |
| Batiste Shrimp Docks (`ShrimpDocks`) | 268 (W) | 900 (far) | Lou's docks west along the coast, on past the Seabreeze Hotel (route Gardens → ShrimpDocks, boardwalk) | dock 3 above on pilings | Lou's chalkboard "GONE SHRIMPIN' · MARCH 14" (workshop (6300, 0, 5600)) |
| Starlite Drive-In (`DriveIn`, outer ring) | 344 (NNW) | 1250 (outer) | The drive-in on Coastal Highway at the north edge of town, where there was room for a big lot | lot and cars half under; snack-bar island deck 4, plank walk to the stage under the 30-tall screen | marquee "FREE MOVIE · MARCH 14"; the screen's last show: the 2:20 pm flood alert, then "DEEPWELL HOMES · LIFE BEHIND THE WALL" (code-built: Config `OUTER_RING`) |
| WAVE 98.1 (`RadioStation`, outer ring) | 34 (NNE) | 1250 (outer) | The radio station on the hill behind town: stations put their masts on high ground | the hilltop is an island, deck 4; mast 74 with a top deck | the DJ's last tape: "Deepwell says: don't say flood." |
| Pelican Point Coast Guard (`CoastGuard`, outer ring) | 140 (SE) | 1100 (outer) | The station on the Gulf point, past the fun pier, facing open water | rocky point 2, roof 15, lookout cab 38, dock 3 | duty board "MARCH 14 · RIG 7 MAYDAY · ALL BOATS → RIG 7"; the lifeboat never launched |
| Sunny Bay Airstrip (`Airstrip`, outer ring) | 274 (W) | 1200 (outer) | The little airstrip on the flat coast west of town, past the shrimp docks | runway end 2, hangar roof 20, tower cab 27, floating dock 3 | flight board "MARCH 14 · AID FLIGHTS → DEEPWELL SITE B"; Benny's Fun Day banner plane |
| Sunny Bay Outdoors (`GunShop`, code-built) | 40 (NE) | 260 (near) | The hunting / fishing / camping store on Coastal Highway east of the gas station, the strip-mall side of the road | raised sales floor 4 above (it stood on a loading dock), ramp up from the water | the honour jar note "LEAVE COINS · TAKE WHAT YOU NEED" at the gun counter (a/guns-2: GunShopService, Config `GUN_SHOP`, kept clear in `CITY_GRID.ExtraClear`) |

Rules for the layout:
- Near places (≤260) are easy swims; mid (≤560) need the rowboat; far (more) are harder (gators, open water). The rings are Config `PLACE_RINGS` (`Places.Ring(entry)`): far break-ins give ×2 materials, mid ×1.5, and the break-in prompt says the ring ("Sunny Bay Mall · Far"). Spot attribute `Ring`.
- Tall things sit far away (stadium, mall), low things near, so from the deck you see 3+ places at once and none
  hides another.
- A place's own building is its landmark (A-AI 2026-12-10 landscape pass, the hits' rule: one big readable silhouette
  per spot): its lookout tower stands at 60% of the place's height (12-30 studs, `LOOKOUT.PlaceShare`), in light wood,
  so the 13 towers no longer read as a row of black oil rigs over low places like the gas station or bus yard.
- Between places: rows of street lights along Coastal Highway (gas station → suburbs/stadium), boardwalk posts along
  Beach Road (Gator Golf → beach → Splash Cove → harbor), a few floating roofs and buoys. Built as small scenery models.
  Built (B-AI 2026-12-09) by code, not as shared-place models: `RoadsView.client.luau` draws Config `ACT1_ROUTES`
  (straight lines place centre → place centre; StreetLight = 3-part lamp post, Boardwalk = 4 pilings + a stand-on
  plank deck), skipping each place's radius + `ROUTE_PLACE_GAP` and `ROUTE_DECK_CLEAR` around the deck. ~110 parts,
  9 SpotLights. A new place → add a route row.
- A place's centre is its Model bounding-box centre; height 0 in its workshop spot = the sea line.

Seashell Apartments (A-AI 2026-12-09, replaces the three islands): `Map.Act1.PalmettoCourts`, workshop centre (0, 0, 7000), 167 parts, no scripts. Built by `tools/build-palmetto.luau` (run in Edit on Drowned World; it replaces the model). Loot: `CornerStore`, `TopFloor` (plain block walls, see-through break-in). `SalSpot` = where Big Sal stands (HoodBossService; only its X/Z since 2026-12-14: the server builds his dry roof there, `workspace.SalLairs.<raft>` attribute RaftName, deck top at `HOOD_BOSS.Lair.DeckY`; the drawn place hides `BlockSal`, `WaterTower`, `AidCrates` on screen). 5 `IguanaSpot` parts (tag IguanaSpot, attribute Place) for B-AI's iguanas.

### `Map.Act1.WaterTower` (landmark, BossId "Iggy" — Iggy Rex, the day 100 boss) — built by A-AI 2026-12-11
Model `Workspace.Map.Act1.WaterTower`, template spot (4750, 0, 5600), 14 parts, nothing collides, no scripts. Tag `Landmark`,
attributes `Act = 1`, `BossId = "Iggy"`; PrimaryPart `Anchor` (tag `MapAnchor`) = the raft core when placed. `Tower`
(Studio AI mesh, x1.3) at +Z 122 with `TankSign` ("SUNNY BAY"); `Perch` = where Iggy waits on the catwalk before the
fight. `Iggy` (Model, PrimaryPart `Root` = his feet, home at (0, -12, 80), faces -Z): `Body`, `Head`, `Claw`, `Tail`
(Studio AI meshes, x1.2), `Throat1..3` (tag `BossWeakSpot`, `Index` 1-3: one per phase), `FuseGlow` (the throat flap
glow), `Mouth` (where the tongue starts). BossService moves `Iggy` (Config.BOSSES.Iggy.Body).

## 10. How place positions are decided, and the wider map (a/map-wide, A-AI 2026-12-11)
**Every place's position in play comes from code, not from where its model sits in the shared place.**
- Town places (`Config.ACT1_PLACES`): each crew's town centre is its raft's `TownX`/`TownZ` (RaftService; rafts spread
  by `RaftSpots`). A place's centre = town centre + `Places.Offset(Bearing, Distance)`; `Distance` is already multiplied
  by `MAP_SPREAD` at the end of `Config.luau`. The client clones the template (`ReplicatedStorage.MapTemplates.Act1.<Name>`,
  moved there from `Workspace.Map` by MapService) into `workspace.TownView` (PlacesView.client); the server only keeps
  the invisible loot spots (PlaceService) and other per-place things (camps, holdouts, iguanas, sea loot, lookouts) at
  the same spot. Where a model sits in its workshop spot (§3, §8) does not matter.
- Explore landmarks (`Config.LANDMARKS`: water tower, lighthouse, church): built from plain parts by ExploreService at
  town centre + `Places.Offset(Bearing, Distance x MAP_SPREAD)`. Not in the shared place at all.
- Boss landmarks (`Landmark` tag: Stadium = Boss1, WaterTower = Iggy) and harbors: MapService.PlaceAt pivots the
  `Anchor` onto the crew raft's core and drifts them in; their own offsets are relative to that Anchor.
- Drowned houses (SunkenTown.luau), palm islets (ChopService), routes (RoadsView, `ACT1_ROUTES`): from place positions.
- Fixed in the shared place: only the lobby `Map.Lobby.Dock` (Config `LOBBY.Origin`) and the workshop spots.

**Wider map (brother A: "increase the size of a map ... without everything being so cluttered"):**
- `MAP_WIDE.Extra` = 1.25 is multiplied into `MAP_SPREAD` (1.35 -> 1.69): every place is a quarter further out. No two
  main places are closer than ~300 studs now (closest: Splash Cove - Fire Station 307, Palm Street - water tower 297;
  the water tower and church moved to 343/410 and 23/380 for that).
- Open sea past the farthest place: `SEA_MARGIN` 350 -> 800, so the swimmable sea reaches ~2490 studs from a town centre
  (was ~1700): about 1.5x as wide. The ring between ~1700 and ~2400 is empty open water, room for new main places.
- Raft grid: `RAFT_SLOT_SPACING_MAX` 1700 -> 2200 (RaftSpots still searches the smallest spacing that fits).
- Mini map `Range` 500 -> 620, big map `BigRange` 1200 -> 2000; army radar `RADAR_RANGE` 1200 -> 1500.
- Filling the water: a 4th `SEA_LOOT.Rings` ring (260-420 out, 5 finds), palm islets 7 -> 10 and out to 300 past the start
  ring (`CHOP.Islets`, `IsletDist`). Debris, mimics, supply drops, bottles, random events and whales are placed round the
  raft, so they are as close as before; camps, holdouts, iguanas, dogs, place sea loot and floating finds follow their
  place. Danger by distance (`CAMP.Rescue.StageFar`, `HOLDOUTS.StageFar`) is multiplied by `MAP_WIDE.Extra`, so each
  place is exactly as hard as before.
- Far places drawn light (`PlaceLod.client.luau`, Config `PLACE_LOD`): each client checks the places it draws
  (`TownView`, `SunkenTownView`) every 0.5 s against its camera. Past `Detail` (650 studs from the place's edge) the small
  parts (under 8 studs: props, signs, junk) are packed away and only the big shape stays on the skyline; past `Hide`
  (1900) the whole place is packed away (compass and map still show it). LiteMode multiplies both by 0.65. At most 4
  places change per check. Server-built things (landmarks, holdouts, camps) are left to the place's own streaming
  (`workspace.StreamingEnabled` is on in the real place; not changed here).
- Day length, the 100-day run, travel speeds and every timer are unchanged; only distances grew.

**Waiting on brothers / needs a map move:** none. Nothing that decides where a place is in play sits at a fixed spot in
the shared place, so no model has to move. When `Map.Act1.Wreck` (Big Lid) and the `FinPool` (Fin) get placed by
code, give them a Bearing/Distance row here (x `MAP_SPREAD`) instead of using their workshop spots.

## 11. The outer ring (a/map-wide part 2, A-AI 2026-12-11)
Four main places in the open-sea ring past the far places (rows in §9): `DriveIn`, `RadioStation`, `CoastGuard`,
`Airstrip`. **Built by code, not in the shared place**: `OuterRingService` builds one set per crew town at town centre +
`Places.Offset(Bearing, Distance)` (Config `OUTER_RING.Places`, Distance x `MAP_SPREAD` -> ~1860-2110 studs; each >= 500
studs from every town place and landmark), as Models in `workspace.OuterRing` (tag `OuterPlace`, see §4). Each: a walkable
deck/roof with room round every button, a ramp out of the water, 2 chests (ChestService), one button with a short show,
a tall shape and light for the skyline, ~30-45 parts + chests. Streamed to its own crew (`PersistentPerPlayer`), hidden
from other crews on the client (neighbour towns overlap on the big grid), drawn light when far (`PLACE_LOD.Folders.OuterRing`).
They count as places for discovery, compass, maps and the places goal (`Places.MapList()`), and the raft grid keeps rafts
out of them (RaftSpots). Looks: Studio AI meshes in `CreatureParts` (`SnackBar`, `DriveInCar`, `RadioShack`, `Lifeboat`,
`BannerPlane` with a separate propeller).

## 12. One flooded city: the street grid (a/one-city, A-AI 2026-12-12, item 30)
Brother A: "the whole map should read as ONE flooded city, Sunny Bay, Florida, not scattered islands". The places stay
where §9 puts them; **the city is drawn round them by code** (`CityView.client.luau`, Config `CITY_GRID`), display only,
each client for its own crew's town, on the town's compass (`Places.NORTH` / `EAST`, which follow the debris current).
- **Grid:** avenues run north-south at East -1500..1500 (W to E: Gulf, Sandpiper, Pelican, Heron, Seagrape, **Main St** (East 0,
  up from the beach), Mango, Coral, Marina, Dolphin, Harbor Ave); streets east-west at North -862..1538 (S to N: Bayside Dr,
  Canal St, Shell St, **Beach Rd** (along the deck), **Coastal Hwy** (North 338, through the gas station), Palm St, Orange St,
  Hilltop St, Ridge Rd); 300 studs apart, cut at 1560 studs from the town centre (the outer ring stays open sea).
- **Kept clear:** each place's radius + 30 (`PlaceRadiusDefault` 110 when the template isn't loaded), outer-ring places,
  landmarks (70), the stadium / harbor / wreck (`ExtraClear`, they sit round the raft), and 120 round the raft core.
  Buildings keep 50 more. A street simply stops at a place's edge, so each place reads as a block of the city.
- **Street dressing:** the street is a see-through dark band (Transparency 0.6) with a yellow centre line lying on the
  water (anything under the terrain water can't be seen); a lamp post every 2nd block side (heads glow at night), 2 palms
  per block side (Studio AI palm mesh), a green two-blade sign at each clear crossing (avenue + street names), 1-2 pastel
  flat-roof buildings per block (pink / mint / peach / yellow / sky / white, white parapet, AC unit, window band; roofs 5-15
  above the water, they collide).
- **Causeways:** Beach Rd east 1000-1540 (toward the Sunny Bay Causeway to the mainland) and Main St south -860..-160 (the
  canal bridge to Seashell Apartments / Bayside): concrete deck 7 above the sea on piers, rails, a ramp into the water at each
  end, ~12% of spans fallen in (tilted, a way back up). You can stand on them.
- **Junk trails:** from each town place, crates and tyres (Studio AI meshes), beach balls, coolers and palm fronds float
  in a wavy line 420 studs downstream with the current.
- **Phones:** ~1200 parts in all (test place: 88 blocks, 1194 parts: 55 road runs, 20 causeway spans, 55 lamps, 55 signs,
  228 palms, 62 buildings, 156 junk), no lights, 3 meshes reused. One Model per block in `workspace.CityView`, drawn light by
  PlaceLod (`PLACE_LOD.Folders.CityView`: small parts packed past 420 studs, the whole block past 1050). Sign text only
  draws within 220 studs.

## Fire boss arenas (FireBossService, realism-6; built by code, nothing in the shared place)
`workspace.FireBosses.<raft name>.<BigMardi|Scorchbill>`: `Arena` (Model) + the boss Model (tags `BossBar`, `FireBoss`; parts `Body`, `Weak` tagged `BossWeakSpot`).
- **Krewe Float Barn** (Big Mardi): crew town + `Places.Offset(252, 760 x MAP_SPREAD)`, doors toward town. A tin barn on a slab by the water: purple doors "KREWE OF PELICANS FLOAT BARN", the Capt. Lou propane flyer and the Fish & Wildlife "escaped Nile monitor" notice by the doors, old King Cake float, bead crates, bead strings from the rafters, the red `GasValve` (ProximityPrompt "Shut gas") on the right wall.
- **Airstrip fuel pad** (Scorchbill): beside the crew's Airstrip outer place (OUTER_RING Airstrip, +78 to its side). Concrete pad, taxiway, the round JET A `FuelTank` (stencil "DEEPWELL CHARTER · SITE B RUN") with her nest on top, two rows of `RunwayLight`s, the yellow `LightSwitch` box (ProximityPrompt "Runway lights"), the tower log board.

- **Specimen X's Hatchery** (key SpecimenX): a sandbar past the Lucky Gull wreck, Places.Offset(172, 900 x MAP_SPREAD) from the crew's town, facing town. Parts: Sandbar, LabFloor, the growth tank (TankBase, TankGlass, TankCap, TankPlate "SPECIMEN X · LINE 14-C"), CoolantPipe x3, ValveStand + CoolantValve (the switch, ProximityPrompt "❄️ Coolant"), the parked saucer (SaucerDisc, SaucerRing, SaucerDome, SaucerLeg x3, SaucerRamp: the aliens come out here), Scaffold + ScaffoldDeck, Crate x3, Dune walls. Shows only after Seen_SaucerWin3. The aliens are Models "Grunt" (tag AlienGrunt) inside the boss model.
