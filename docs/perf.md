# Performance: measured before fixing (A-AI, 2026-12-10)

Brother A: "a lot more FPS drops as we progress". This page holds the numbers; the fixes follow in the order they point to.
Low-end guidance from Roblox to compare against: **under ~1,000 draw calls and under ~1 million triangles in view.**

## How it was measured
- Real place "Drowned World", Studio Play on the PC (dev at `af9fe44`/`bbcee7e`), one player, window 1549 x 889.
- At each spot, over 6 seconds: frame times (RenderStepped), the MicroProfiler (LibMP: `cpu_frame_time_microsec`,
  `gpu_device_time_microsec`, averaged over the captured frames), render stats (`Stats.RenderBreakdown` = draw calls and
  triangles by kind, plus `FrameRateManager.Batches`), memory (`Stats` totals and `DeveloperMemoryTag`s), data received,
  and the Script Profiler (`ScriptProfilerService`, 1 kHz) top 10 on the client and on the server, in ms of script time per
  second of play (1000 = one whole CPU core). The script: `tools/perf-measure.luau`.
- **Studio caveat:** Studio runs the server, the client and the editor in one process on one PC, so the server's work
  stalls the client's frames here, and memory is the whole Studio process (3 GB; Luau heap ~930 MB includes the server
  and Studio's plugins). A phone runs only the client. Phone numbers: use the hidden readout below.

## The table

| | Lobby (Dock, 20-40 s after the server starts) | Raft, day 1 (after the intro) | Town at night (3 mutants, 1 mimic, Glowjaw out) |
|---|---|---|---|
| **FPS** | **12.6** | **31.8** | **31.4** |
| Frame ms (avg / p95 / worst) | 79.5 / 115 / **999** | 31.4 / 45.4 / 55.0 | 31.9 / 40.3 / 47.4 |
| MicroProfiler CPU / GPU ms | 57.5 / 2.6 (1 frame captured) | 31.2 / 8.2 | 33.1 / 9.8 |
| **Draw calls** (3D scene) | 37 | **873** | **937** |
| Draws by kind | Opaque 28, UI 4 | **Terrain 598**, UI 145, Opaque 112, Transparent 12 | **Terrain 641**, Opaque 138, UI 138, Transparent 12 |
| All batches incl. UI | 86 | 962 | 1,048 |
| **Triangles** in view | 48k | **737k** (Terrain 394k, Opaque 339k) | **779k** (Terrain 429k, Opaque 346k) |
| Memory (Studio process) | 3,011 MB | 3,086 MB | 3,105 MB |
| Memory list (top) | Internal 1678, LuaHeap 927, Script 285, GraphicsTexture 194, Instances 133, TerrainVoxels 86, BaseParts 61, Gui 59 | Internal 1698, LuaHeap 921, Script 285, GraphicsTexture 228, Instances 134, GraphicsTerrain 110, TerrainVoxels 89, BaseParts 67 | Internal 1698, LuaHeap 929, Script 285, GraphicsTexture 238, Instances 134, GraphicsTerrain 113, TerrainVoxels 89, BaseParts 67 |
| Instances (client) | 84,639 | 90,127 | 90,097 |
| Client scripts, ms/s | 150 | 350 | 315 |
| Client top 10 (ms/s) | Compass 93.1, PlaceMarkers 26.9, PlayerModule 5.8, Hook 1.8, MicInputManager 1.7, SettingsHub 1.6, RbxCharacterSounds 1.5, Mimic 1.4, LobbySky 1.4, LobbyHud 1.3 | **Compass 190.4**, PlaceMarkers 44.6, Wreck 17.5, SeaFloorView 14.8, PlayerModule 9.5, SurfaceLife 5.3, RaftDeck 5.1, FxCull 4.3, ObjectiveCard 3.9, Bird 3.9 | **Compass 165.8**, PlaceMarkers 45.5, SeaFloorView 18.3, Wreck 14.2, PlayerModule 10.7, FxCull 4.5, ObjectiveCard 3.9, BossBar 3.8, Hook 3.5, CreatureLife 3.3 |
| Server scripts, ms/s | **554** | 28 | 31 |
| Server top (ms/s) | **SeaService 518.3**, DebrisService 12.6, StudioNetworking 7.9, PetService 5.6, DayCycleService 2.7, MutantService 1.2, ExploreService 0.9, LobbyService 0.7, AlienService 0.6, CraftingService 0.5 | DebrisService 14.6, PetService 3.8, DayCycleService 3.5, StudioNetworking 1.2, MutantService 1.2, CraftingService 0.5, ProfileStore 0.5, IguanaService 0.4 | DebrisService 13.3, PetService 4.6, MimicService 3.4, DayCycleService 2.1, ExploreService 1.4, MutantService 1.3, NightHunterService 1.2, FishingService 0.6, AlienService 0.5 |
| Server heartbeat / physics ms | 1.5 / 0.57 | 1.2 / 0.72 | 1.7 / 0.63 |

Already fixed before this table (same day, `FxCull.client`): ~85 sunken chests (smoke bubbles 4-6 s each) and ~30 sea-loot
mists kept **183 particle emitters** running all over the map. Raft at day: **26.7 fps with them, 35.6 fps with all
emitters off**; now only the ones within 160 studs of your camera run (34 on) and the raft reads ~32 fps. Lights (180
PointLights, no shadows) and the screen effects cost almost nothing on the PC (< 1 fps each).

## The three biggest costs
1. **Terrain drawing: ~600-640 of the ~900 draw calls and ~400k of the ~750k triangles.** SeaService fills the whole sea,
   the sand floor, the city streets (asphalt / concrete / pavement swaps) and the Dock harbour with real terrain, and all
   of it is drawn. On the raft and in the town we sit at **87-94% of the 1,000 draw-call budget** and ~75-80% of the 1M
   triangle budget, before any crewmates, bosses or more raft pieces. Opaque parts (the places, the raft) are the other
   ~340k triangles.
2. **Per-frame client UI loops: Compass (166-190 ms/s) + PlaceMarkers (45 ms/s) = ~210-235 ms of every second, about
   7 ms of each 31 ms frame, two-thirds of all client script time.** Every frame the compass re-sorts every place,
   builds attribute-name strings, and re-writes every icon's text, size, colour, position and z-order even when nothing
   changed; the markers do the same in 3D. On a phone's slower CPU this grows ~3-5x.
3. **Server start-up sea build: SeaService 518 ms/s (half a CPU core) and frames up to 1 s long while the first player
   stands on the Dock.** It builds the sea, floor and streets in big terrain calls with few pauses. It ends after the
   first minute or so, but every new server does it, and in Studio it stalls the client (12.6 fps in the lobby).
   On a live server it means a laggy first minute (late replication) for the first crew in.

Smaller: SeaFloorView + Wreck (client, ~30 ms/s), DebrisService (server, 13-15 ms/s: debris drifting by CFrame every
frame), PetService (4-5 ms/s). Server-driven motion is small at this player count.

## What the numbers point to (next segments, in order)
1. **One update loop** (biggest sure win for the least risk): Compass + PlaceMarkers update only what changed, and at
   ~10 Hz for the slow parts (found/unknown sets on attribute change, sort only when you move far); positions per frame
   only for visible icons. Target: client scripts under 100 ms/s on the raft.
2. **Lighter drawing:** cut terrain draws (smaller sea/street area around each town, fewer street material swaps,
   maybe a flat mesh sea floor far away), then opaque triangles of far places. Target: under 600 draw calls and 500k
   triangles on the raft.
3. **Server start-up sea build:** yield every terrain call and spread it out, or build it once into the place.
4. **Less server-driven motion** (DebrisService / PetService CFrame each frame): small now; recheck with a full crew.
5. **Sound.**

## Hidden developer readout (for phones)
`DevReadout.client`: tap the **Day** label at the top **5 times quickly** (phones), or press **Ctrl+Shift+F**. A black
box bottom-right shows FPS (and the worst since it opened), frame time, CPU and GPU ms, draw calls and triangles
(`Stats.SceneDrawcallCount` / `SceneTriangleCount` + shadows + UI), memory (total + Luau), data received per second,
instances, and lite mode. Same taps close it. Phone test: open it on the raft by day, then in the town at night, and note
the numbers here.

| Device | Spot | FPS | Frame ms | Draws | Tris | Mem MB | Recv KB/s |
|---|---|---|---|---|---|---|---|
| (brother's phone) | raft, day 1 | | | | | | |
| (brother's phone) | town, night | | | | | | |

## Segment 2 results (A-AI, 2026-12-10): one update loop + spread-out sea build
Same place, same PC, same measuring script, camera pointed at the horizon like the first table.

| Raft, day | Before | After |
|---|---|---|
| **FPS** | 31.8 | **49.4** |
| Frame ms (avg / p95 / worst) | 31.4 / 45.4 / 55.0 | 20.2 / 23.8 / 25.8 |
| Draw calls / triangles in view | 873 / 737k | 732 / 816k (about the same view) |
| Client scripts, ms/s | 350 | ~185-250 (day; the rest is Roblox's own camera/input scripts and SeaFloorView) |
| Compass, ms/s | 190.4 | **0.6-1.5** |
| PlaceMarkers, ms/s | 44.6 | **2.0-2.5** |

| Lobby (first minute of a new server) | Before | After |
|---|---|---|
| FPS | 12.6 | **~50-54** |
| Worst frame | 999 ms | 27-41 ms |
| Server SeaService | 518 ms/s, then a **script timeout** (10 s unyielding city-floor swap: the Dock harbour and the map's water parts after it were never built in Studio) | 6 ms per frame, no timeout |
| Whole sea built | never (timed out) | water everywhere first; the painted street floor finishes in the background at ~4 min (`workspace.SeaBuildSeconds`) |

What did it: the compass measured every place's 3D bounding box (`Places.Radius`) every frame and rewrote every icon
every frame; now radii are measured once, the slow state (found / ❓ / where you are) updates 4 times a second, and GUI
properties are written only when they change. PlaceMarkers measured every place model's top 10 times a second; now once.
The sea is 13,800 x 13,800 studs (every raft slot + places + margin); it is built in 128-stud calls with a 6 ms budget
per server frame, Dock harbour first.

Next top costs on the raft: **SeaFloorView 34-43 ms/s**, Wreck 16 ms/s (client), DebrisService 15-19 ms/s (server),
and terrain draws (~545 of 732). Next segment: lighter drawing (smaller sea and street floor = fewer terrain draws and
a much shorter build).

## Segment 3 + 4 (A-AI, API session 10, 2026-12-14): measured first, one fix
Test place (`tools/test-place.ps1`, one raft, no Map buildings), Studio Play, camera 14 studs over the raft looking at the
horizon, after the sea build finished (`SeaBuildSeconds` 163-168).

**Terrain draws are the water surface near the camera, not the sea's size or the street paint.** Terrain 220 draws /
162k tris; then, one change at a time (server terrain edits, same view):

| Change | Terrain draws / tris |
|---|---|
| none | 220 / 162k |
| every street (Asphalt/Concrete/Pavement/Ground) turned to Sand, 6,000 studs round | 220 / 162k |
| + all terrain cleared beyond ~1,200 studs | 220 / 162k |
| + sand floor cleared beyond 400 studs | 220 / 162k |
| + water cleared beyond 600 studs | 218 / 149k |
| + no sand floor at all within 768 | 185 / 132k |

So shrinking the sea (the planned segment 3) would not cut draws: they come from water + floor chunks within ~600 studs,
which every raft needs (swim, dive, no falling through). Not changed. The bigger terrain counts in the real place
(545-640) come from the places' own land and TerrainShapeService shoals; the only real lever left would be a flat
mesh/part sea far out with terrain water only near players (big change, swimming and physics depend on it): not now.

**SeaFloorView is no longer a cost:** 6.7 ms/s on the client (was 34-43); every client script is now under ~7 ms/s.

**Server (segment 4):** after the build the server runs ~50-60 ms/s of scripts. Top was DebrisService 22.7 ms/s: every
frame, every floating piece re-scanned all of its raft's pieces (`raftEdge`) and wrote its CFrame one by one. Now the
edge is measured once a second per raft and the drifting pieces move in one `BulkMoveTo`: **22.7 -> 8.6-9.6 ms/s**
(12 of 13 pieces seen moving in 2 s). TerrainShapeService runs ~230 ms/s for a short while right after the sea build
(one-off per town, yields). Sea build in the test place: 163-168 s, 6 ms per frame (no long frames).
Next if needed: MutantService / MimicService (~7-10 ms/s each) with a full crew; sound.
