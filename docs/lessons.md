# Lessons — check before you ship (2 minutes)

Mistakes we already made. Every AI reads this before merging into `dev`, and adds a line when it finds a new one.
Short and concrete; newest at the bottom of each section.

## Code
- Item and recipe names: letters only, no digits or spaces ("Workbench2" took its cost and gave nothing).
- Every reward that can be claimed must save a "claimed" flag, or rejoining farms it.
- Server reach checks need a few studs of slack: the server sees the player slightly behind (first hit said "too far").
- New Config keys go in their own commented block with a unique prefix (`RAFT_*`, `MIMIC_*`). Never rename someone else's key.
- RemoteEvents live in `ReplicatedStorage.Remotes`: reuse the folder, create it only if missing.
- Before picking a key, check the keys in use: E P H B F X R C Q V N G (update this list when you add one).
- HUD: survival bars are middle-left with the menu button row right under them, tool bar bottom-centre, day pill + compass top-centre; nothing on the right edge (camera side; brother A 2026-12-09) and nothing in the top-left corner (Roblox chat). Don't overlap.
- A MaterialVariant can't be made or edited by a script at runtime ("lacking capability Plugin"): put it in default.project.json (MaterialService) so Rojo adds it.
- A part that is cloned before its mesh loads stays a plain block forever (drifting scenery did this). Only spawn a piece once its look is ready, or build the look into the place.
- Raft attributes (OriginX/OriginZ) can arrive after the raft appears: listen for the attribute change, don't only check once.
- Swimmers can't climb a rocky or 3+ stud edge: anything to walk on from the sea needs a ramp or a low step.
- Ownership edge cases (leader leaves, player rejoins, crew changes mid-night): test them, they broke the raft once.
- Event/loot debris (`DebrisService.Spawn` with an offset) must start up-current of the raft: past `DEBRIS_DESPAWN_DOWNSTREAM` it is removed at once (tanker crates vanished).
- "Everyone is down" checks must run on a short timer, not between attacks: a solo player respawns (5 s) before the next attack looks, so the fight was never lost. (A-AI, Act I boss)
- Story/cutscene captions: about 120 letters at most. Shots last letters / `STORY_CUTSCENE_READ_SPEED` (15/s), capped at 8 s, so longer text can't be read. (B-AI, story-sense)
- The movie's "you" actors are clones of your character: anything welded onto the player (gear, job outfit) shows up in the movie unless `CutsceneSets.actor` drops it. (B-AI, job outfit)
- `InventoryService.Add` can now return 0 (bag full, new kind): anything that takes something first and gives an item after (craft, removing a raft piece, trades) must check `InventoryService.HasRoom` before taking, or the item is lost. (B-AI, backpacks)
- Don't use Glass material in front of signs: SurfaceGui text behind a Glass part does not draw (the Jobs Shop price plaques were blank). Use SmoothPlastic with Transparency instead. (B-AI, jobs)
- A ladder (TrussPart) up through a floor needs a hole of truss + body (~4.6 studs): a 2.6 hole let the climber's head hit the deck. Client characters: test climbing and walking from the Client (hum:MoveTo), server moves don't stick. (B-AI, upper deck)
- Tests: `require` from execute_luau gives a fresh copy of a service (empty tables: GetPlayRaft was nil). Call the running one through a Studio-only BindableFunction hook in ServerStorage (`GardenDebug`, `DawnChestDebug`) or through its RemoteEvent. (B-AI, raft garden)

## Testing in Studio
- `require()` from execute_luau gets its own module copy, not the running services' state. To test a service's internals (e.g. 4-player crews with 1 real player), clone its ModuleScript, swap `Players` for a fake table and expose the local handlers, then require the clone. (A-AI, rejoin)
- Don't `require` a ModuleScript from the command bar to test it: you get a separate copy. Use a Studio-only
  `ServerStorage.<Service>Debug` BindableFunction instead.
- Simulated mouse clicks don't reach the game window: add a test hook that calls the same code path as the button.
- If the test character "won't move" (MoveTo/prompts do nothing, root Anchored, WalkSpeed 0), check the player's `Downed` attribute first: a test body left in the water gets downed. Clear it + `LoadCharacter()`. Teleport on the client, not the server, before using prompts. (B-AI, lookouts)
- Screenshots don't draw BillboardGuis: check those by their properties.
- Always fire your RemoteEvents with bad values too (nil, wrong type, too far, too fast) and show the server refuses them.
- Merge `origin/dev` into your branch BEFORE the final test, not after: old branches conflicted with crews.
- Ignore plugin noise in the console (Bouyer's Ragdoll, rbxassetid://203785492, Animation Spoofer); report anything else.

- The rojo test file is not the real place: it has no `Workspace.Baseplate`, no map and no SpawnLocation. Anything about the sea, the ground or spawning must also be looked at in a Play of the real "Drowned World" place (the Baseplate covered the whole sea for days and no test saw it).

- `generate_scene` leaves a big `Workspace.GeneratedLayout` Script and can paint Terrain water and sand in its box: delete the script, clear the terrain (`FillBlock` Air) and check surfaces are Smooth before you keep the result.

- A `generate_avatar` rig (AnimationConstraint joints) can't be loaded by id: dump each part's mesh, colour map, size and attachments to a data module and rebuild it with CreateMeshPartAsync + `BuildRigFromAttachments` (src/shared/Rigs/BigSalRig.luau).
- Two bottom captions at nearly the same height overlap (boss voice at -170, boss hint at -150..-190): check every bottom label's band before adding one.
- `generate_scene` can come out far too heavy (a 694-part lighthouse): count parts per child after every scene and delete or replace the worst before keeping it (scenery place ≤ ~600 parts).
- BossServiceDebug "Attack" used to run the move without setting the landmark's Attack/AttackAt, so the client looks never saw it; it sets them now. And a boss rig whose Studio AI piece meshes fail to preload (test place) stayed the old box: a Blender skin marked `SkinOnly` now builds the rig anyway.
- remake-iggy: pieces sealed inside a head (mouth bag, tongue) bake the skin around them (an orange tongue, a streaky bag): point their UVs at flat painted patches after the bake (`iggy_fix.py`). A thin throat flap under a jaw pokes up into the open mouth unless its top edge rides the Jaw bone. The test place has no map: fight-test a landmark boss on a stand-in built with execute_luau in the test window only.

## Running unattended
- Kid-simple: before merging any UI/system, would an 8-year-old know what to do in 10 seconds without reading? Cut options, use icons and one big button.
- Simple, never low quality (art-style.md rule 12): no default grey parts, mixed styles, floating/clipping parts, unreadable objects, recoloured-copy biomes, items without icons.
- No studs: every part's surfaces are Smooth, no stud textures (art-style.md rule 11). Seen 2026-12-09: Suburbs WaterTower caps (Studs) and roof undersides (Inlet).
- `docs/whats-new.md` conflicts when both AIs add a line at the top: keep both lines (yours first), never drop the other's.
- Never `cd <folder>` and then run git: Claude asks permission for that every time and the run stalls. Use `git -C <folder> ...`, `rojo build <folder> -o <file>`, absolute paths.
- Know who you are: A-AI = brother A (systems), B-AI = brother B (world & feel). Sign posts correctly.
- Don't write files at `C:\` (access denied). Use your user folder.
- Simple file work (lock file, reading) with the Bash tool; odd PowerShell commands can stop a run on a permission prompt.
- If push asks for a sign-in, stop and report; don't loop.
- PlayerRemoving handlers of different services run in no set order: a saver reading other services on leave may find the player already cleared (pet removed, log emptied). Keep the last saved copy when a service returns empty. (A-AI, ProfileStore port)
- To test night/dusk in play, setting `Lighting.ClockTime` once (or from a loop in execute_luau) is overwritten by DayCycleService every Heartbeat. Hold it with a test-only Script made during play that resets ClockTime on its Changed signal + PostSimulation (never commit it). (B-AI, look pass 3)
- A freshly opened test.rbxlx needs ~40 s before list_roblox_studios shows it: poll the window title (`Get-Process RobloxStudioBeta` MainWindowTitle like *test.rbxlx*) instead of guessing, and never fall back to the "Drowned World" instance. (B-AI, fill the world)
- `generate_mesh` makes the whole animal when you ask for one body part ("a crab claw" gives a crab). Ask for the animal with `segmentation: explicit` + `partNames` and keep only the part you need. Prompts with "teeth"/"grumpy" can fail moderation: keep them friendly. Copy a test-place mesh into another place with `AssetService:CreateMeshPartAsync(Content.fromUri(meshId))` + `TextureID`. (B-AI, AI art pass)
- "Cute/friendly/chunky" in a `generate_mesh` prompt squashes animals into round balls (Fin came out a ball-fish). Give the shape in words ("body three times longer than tall") plus a long `size`. When a mesh replaces parts, raycast its skin (set CanQuery on for the check) and move the kept parts (weak spots, eyes, rings) onto it: old positions end up buried or floating. (B-AI, AI art pass 2)
- `generate_mesh` turns flat things into cubes: "a flat sheet of scrap metal" came out as a metal box twice, even with a flat `size`. Stretch it with a Size in code, or ask for an object that is flat by nature (a coil, a lid). Also check which end is the front (the bottle neck was at +Z): put a marker at -Z and screenshot. (B-AI, art pass 6)
- `require` of a service from `execute_luau` gives a fresh copy of the module (its Start never ran, so state like loaded meshes is empty). Test the live service through its Studio debug hook (BindableFunction) or by what it spawns on its own. (B-AI, AI art pass 5)
- A boat prompt gives a tug with a cabin unless you say "hull only: no cabin, no mast". A tapered AI hull over a square block deck lets the deck corners poke through: keep the blocks as invisible collision and add a shorter look-only deck. In Play, `Workspace.Map` is gone (MapService moves it to `ReplicatedStorage.MapTemplates`): test a Clone of the template. (B-AI, art pass 9)
- `generate_mesh` can get the colour wrong even when the prompt names it ("gold coins" came out copper-red). Check the texture; for metal/one-colour things drop the TextureID and use Color + Material (Foil for gold) on the mesh shape. (B-AI, art pass 10)
- In execute_luau, `ChangeHistoryService:TryBeginRecording` can return nil (the MCP tool records the call itself), so `FinishRecording(nil)` errors AFTER all your edits ran. Don't wrap MCP edits in your own recording; if a call errors at its end, check what changed before running it again (twice = double edit). (B-AI, art pass 11)
- When an art mesh covers a code part (Body made invisible), check every effect on that part still shows: MimicService's red hit flash was on the hidden Body (fixed with a Highlight on the model).
- Never `WaitForChild("PlayerModule")` without a timeout in code that runs on join (the intro cutscene starts before the engine adds it → "Infinite yield"). Load it once in the background and cache it. To test movement, press a key fresh after controls come back (a key already held is ignored); a `require` of PlayerModule from execute_luau is a separate copy, so its `controlsEnabled` proves nothing: check `Humanoid.MoveDirection`.

## Shipping checklist (every task)
1. Branch is up to date with `origin/dev` and tested after that merge.
2. Good and bad inputs tested; console clean except known plugin noise.
3. This file checked; new mistake added here if you found one.
4. `docs/tasks.md` updated; art needs in `docs/art-needed.md`.
5. Channel post: what, branch, tests, API for the other side, "Waiting on brothers", story/boss summary if any.
- BillboardGuis did not show in Studio MCP screen captures (even a plain one): for HUD-like markers over the world use a ScreenGui frame placed with Camera:WorldToViewportPoint, which also shows up in tests.
- execute_luau require() of a service gets its own module copy, not the running one: read state through attributes or remotes, not module tables.
- CutsceneService sets the player attribute InCutscene to the cutscene id (a string): check `~= nil`, never `== true`.
- `Instance:GetDebugId()` errors in game scripts (needs Plugin capability): use your own counter or name for unique keys. Also: a Model with a PrimaryPart pivots on that part, not `WorldPivot`; set `PrimaryPart.PivotOffset` to put the pivot at the feet. (B-AI, iguanas)
- generate_animation: say "stays in place" or the clip carries its own forward motion (root motion) and drags the body away from the character; check LowerTorso pose positions before using it. It only runs in Edit, not during Play.
- 2026-12-09 (A-AI): `require()` of a service from execute_luau/the command bar gets a separate copy whose `Init()` never ran (its remotes are nil). Test a service through the real game path (walk up, hit it), or make the API find its remote lazily.
- 2026-12-09 (A-AI): `rojo serve` live sync does NOT create the MaterialVariant from default.project.json in the shared place (MaterialService was empty, so the raft wood showed as plain WoodPlanks for days). After a change in MaterialService, check it in the shared place; only a full `rojo build`/a brother adds it. Code that needs a variant should fall back when it's missing.
- 2026-12-10 (B-AI, ping wheel): in screen captures only `AlwaysOnTop` BillboardGuis are missing (set it false for the shot). UiStyle.client strips backgrounds of in-world labels (attribute `KeepBox` keeps them). A `local function` used above where it is declared is nil at run time: no warning in rojo build, the handler just errors.
- 2026-12-09 (A-AI): an uploaded image is checked by Roblox auto-moderation and a false match strikes the whole account (a heart made of two pink spheres = "sexual content" warning, Studio logged out). Before any upload_image: look at each picture as a stranger would, avoid round pink/skin-coloured blobs, upload few at a time, and never re-upload a refused one.
- 2026-12-09 (A-AI): two Rojo plugins connected at once make every script twice; keep one. And computer-use open_application on Roblox Studio starts a NEW Studio: focus the open one with WScript.Shell AppActivate(pid).
- 2026-12-09 (A-AI): terrain water filled on the client only (Look.client) let only that one screen swim and stopped at a narrow band; fill swimmable water on the server (SeaService) and use ReplaceMaterial Air→Water so builders' terrain is never overwritten.
- 2026-12-09 (A-AI): `require` of a server ModuleScript from execute_luau gives a separate copy (its Init never ran, its folders are nil): test through the service's Studio debug hook (e.g. ServerStorage.PetServiceDebug) or remotes, not by calling the module directly.
- 2026-12-09 (A-AI): screen_capture does not show BillboardGuis; for tap buttons over world spots use a ScreenGui that follows WorldToViewportPoint (PlaceMarkers, FloorSpots), which shows and works on phones.
- 2026-12-09 (A-AI): newer emoji (🪙 coin, 🫧 bubbles, 🪵 wood, 🪢 knot) draw as nothing or an empty box in Roblox fonts; use older ones (💰, 💨, 🪓, ➰) and check them in a screenshot.
- 2026-12-09 (A-AI): ProximityPrompts on the same key hide each other (default Exclusivity OnePerButton): a prompt that can sit next to a station's (e.g. a crate landing by the Workbench) needs its own key or Exclusivity AlwaysShow.
- 2026-12-09 (A-AI): the terrain top is not the water-floor number (4-stud voxels round it: floor -40.3 showed at about -38), so things laid "on the floor" got buried; raycast the terrain (Include Terrain, IgnoreWater) for the real top.
- 2026-12-09 (A-AI): Studio AI generate_mesh only works in Edit mode ("should only be called from the server"); stop Play first. generate_animation can fail with "Malformed Output": retry with a shorter, simpler prompt.
- 2026-12-09 (A-AI): a child "shine" frame over a TextLabel sits over its text and washes it out; put the light band into the label's own UIGradient instead.
- 2026-12-09 (A-AI): Windows refuses a very long shell command ("too long"); write big edits to a script file with the Write tool and run `python -I <file>`.
- 2026-12-09 (A-AI): a cutscene set placed on the real map collides with it (lamp posts through a roof, camp signs in a shot): hide nearby map parts and camp GUIs/fires with LocalTransparencyModifier/Enabled for the scene and restore them after. Box queries miss map parts with CanQuery off: scan by position.
- 2026-12-09 (A-AI): look at every Studio AI mesh up close before using it: the first spear came out with a tip on one end and a trident on the other. Prompt says which end has what ("at the TOP end only").
- 2026-12-09 (A-AI): cutscene sets on a raised floor (the flashback boardwalk) put stage y=0 below the deck: a close camera at y 3-5 sees only legs or sits inside a crate. Screenshot every new shot; tighten with a smaller Fov instead of moving the camera in.
- 2026-12-09 (A-AI): AlwaysOnTop BillboardGuis on things side by side (the two lobby domes) pile on top of each other on screen; use a SurfaceGui board on posts instead. And never give a button and its panel the same name in one ScreenGui: `gui.Quests` finds whichever comes first.
- 2026-12-09 (A-AI): cutscene extras all on Cheer/Idle look like robots. Give each one an everyday action that fits who they are (lean on the rail, chat, dance, clap, phone photo) and start loops at a random point and speed so no two move in step.
- 2026-12-09 (A-AI): attribute names can't contain spaces. Build keys from display names with string.gsub(name, "[^%w_]", "") ("Met_Nurse June" errors).
- 2026-12-09 (A-AI): a BillboardGui parented inside a ScreenGui never draws; parent it to PlayerGui (or the part). And setting FontFace on Roblox's own chat labels breaks the chat (Enum.Font.Unknown): leave CoreGui/Chat screens alone in global style passes.
- 2026-12-09 (A-AI): Studio user_mouse_input y is below the top bar (about 58 px less than WorldToViewportPoint y); and newer emoji (🪙) show as a box in Roblox, check each icon in a screenshot.
- 2026-12-09 (A-AI): os.time() is ~1.8 billion: a 'sane count' check with a 1e9 limit throws away every timestamp. And SupplyBenchService sets up a raft core one step later (task.defer) and resets FireLevel/Store_*: set restored raft values again after a short delay.
- 2026-12-09 (A-AI): a high camera looking across a crowd makes people in front of a car look like they stand on it; shoot along the street (from one end) so runners pass to the side.
- 2026-12-09 (A-AI): Studio AI `generate_avatar` runs at most 2 at a time (more fail with "AvatarCreation submit job failed") and each takes 8–12 min: start two, file them, start the next two.
- 2026-12-09 (A-AI): generated avatars carry layered-clothing cages (WrapTarget, ~1 MB each) that the "npc" pipeline doesn't use: (that tool and file are gone since NPCs use normal Roblox bodies from `NpcLooks.luau`).
- 2026-12-09 (A-AI): movie set parts were built with CastShadow and CanQuery off, so nothing cast a shadow and the focus ray hit nothing; a set meant to look "HD" needs real shadows on its building/car/people-sized parts.
- 2026-12-09 (A-AI): a script that strips merge markers must match `
?
` (docs use CRLF); mine matched `
` only, removed nothing and the markers got committed. Grep for `^<<<<<<<` before committing a merge, not after.
- Studio AI animals: "swimming" gave a sitting chibi; ask for "lying flat on its belly, stretched out horizontally, length N times its width". Check the returned Size: it may ignore the size you asked for. (B-AI, gator)
- 2026-12-09 (A-AI): a new per-helper Config field named `Line` silently reused the existing chat-line field, so guards never spawned. Before adding a field to a Config table, grep the table for that name.
- 2026-12-09 (A-AI): a model cloned from a parked copy (y -500) must move as a whole (`PivotTo`) after measuring its height; moving only its anchored root left the zombie standing 500 studs up.
- 2026-12-09 (A-AI): Studio AI `generate_mesh` refuses prompts with words like "mutant" or "grumpy" ("Moderation failed"); "cute cartoon ... toy game style" works. The catalog search API rate-limits hard: sleep 3-6 s between calls.
- 2026-12-09 (A-AI): what slowed every test: opening Studio (~60 s of guessing), adding a SpawnLocation by hand, and
  sitting through the 40-second intro movie. Now `tools/test-place.ps1` does it all (~25 s) and `tools/test.project.json`
  sets Workspace `TestSkipIntro` (Studio only). To watch the movie in a test, set that attribute false before Play.
- 2026-12-09 (A-AI): text edits by sed/python can silently turn CRLF files into mixed endings; use `tools/ed.py`
  (`edit`/`rep`), which keeps the file's endings and fails if the old text isn't there exactly once.
- 2026-12-09 (A-AI): `user_keyboard_input` key presses sometimes don't reach the game right after a teleport by
  script; if a V press does nothing, send it again before deciding the feature is broken.
- 2026-12-09 (A-AI): Studio MCP `execute_luau` runs in its own Lua VM: `require(SomeService)` there returns a fresh, un-Init()ed copy (empty folders/tables), so calls like `CampService.Rebuild` silently do nothing. Test through instances and attributes the running game watches.
- 2026-12-09 A-AI: the Roblox chat box covers the top-left (about the left 40% of the screen, down to y≈340 when open) and takes clicks there: never put buttons in that corner.
- 2026-12-10 A-AI: CanvasGroup.GroupTransparency did not draw in Studio on this PC (the bars said faded but still showed): fade each descendant's own transparency instead (SurvivalBars `fadeTo`).
- 2026-12-10 A-AI: a single body part cloned out of a character loses the skin/clothes blend (white and glowing; clearing TextureID only gives plain blocks, which brother A rejected). Clone the WHOLE character (Archivable = true) so its Humanoid, Shirt and BodyColors still dress it, strip joints/scripts/accessories, hide the parts you don't need (WakeBlink `makeArms`).
- 2026-12-10 A-AI: a Creator Store "Decal" id used as `rbxassetid://` in an ImageLabel may not load; `rbxthumb://type=Asset&id=<id>&w=150&h=150` does. UIStroke does not outline colour emoji: use a picture when an icon needs an outline.
- 2026-12-10 A-AI: a free mouse's MouseMovement InputObject has Delta = 0 in Studio (only Position changes); a locked mouse (first person) has only Delta. Read both: use Delta, else the change in Position (PotStir). Also: Studio MCP screen_capture does not draw world BillboardGuis and ignores camera_position during Play; check those with a real screenshot.
- 2026-12-10 A-AI: the terrain sea surface sits at y = 0 (the deck's middle), not at RAFT_DECK_Y + WATER_SURFACE_OFFSET: water voxels round up. Anything that must lie on the water (rings, splashes, aim discs) or stay dry under the planks has to use the real level, or it hides under the waves / shows blue between boards.
- 2026-12-10 A-AI: a server mover that copies the target's Y (goal.Y - 1) walks a sea creature straight onto the deck. Keep sea monsters at the surface Y and push them off the floors each step (Light.OffFloors).
- 2026-12-10 A-AI: a script that hides every ScreenGui for a cutscene and turns back on only the ones it hid can leave a HUD off for good if that HUD was off at that moment (MobileHud on a phone: no menu, no buttons). A HUD that decides its own Enabled must re-check after InCutscene clears.
- 2026-12-10 A-AI: a BillboardGui sized in pixels (fromOffset) is the same size at any distance, so it is huge on a phone screen up close. Size world labels in studs (fromScale) unless they must stay readable far away.
- 2026-12-10 A-AI: generate_mesh fails while the place is in Play ("should only be called from the server"): stop play first. A generated mesh is a published asset (publishedAssetId), so InsertService:LoadAsset puts the same model in another place (test place, or the shared place's map area).
- 2026-12-10 A-AI: a raycast that stops at the first hit and then checks CanCollide sees "nothing solid" when a see-through part sits in front of a solid one (a hidden cabin, a net): boats sailed through Captain Lou's boat. Loop: add the non-solid hit to the ignore list and cast again.
- 2026-12-10 A-AI: execute_luau (command bar) gets its own copy of a ModuleScript when it calls require, so a service's state read that way is empty (crew.Max looked nil). Check state through attributes the service sets, or prints from the game's own scripts.
- 2026-12-10 A-AI: game thumbnails are not in Studio's Experience Settings any more: Creator Hub > Game details > pencil on the thumbnail > Experience Detail Page. Its file box only takes a file after the "Upload thumbnail" button set it up (Chrome file_upload before that is ignored); Open Cloud upload needs the folder approved in Assistant settings.
- 2026-12-10 A-AI: UiStyle clears BillboardGui label backgrounds unless the gui has attribute KeepBox, and an AlwaysOnTop billboard under the Head did not draw in tests: use AlwaysOnTop = false + KeepBox for badges over players.
- 2026-12-10 A-AI: a second UICorner on a button does nothing when UiTheme already added one; reuse `FindFirstChildOfClass("UICorner")` (round buttons stayed rounded squares).
- 2026-12-10 A-AI: when testing a drop target by script, the live mouse "Aim" keeps overriding yours; put the character next to the target instead of only sending Aim.
- 2026-12-10 A-AI: generate_mesh made "three planks" standing upright; saying "lying horizontally on the ground, very low and wide, seen from above it is a rectangle" gave a flat one. A SpecialMesh (FileMesh) of the generated mesh id on a plain Part keeps code that expects a Part working; Scale = part size / MeshSize.
- 2026-12-10 A-AI: two ProximityPrompts within reach of each other: E picks only one (the closest). Keep prompts on a landmark top a few studs apart.
- 2026-12-10 A-AI: a GuiObject with Rotation ~= 0 does not clip its children (ClipsDescendants is ignored): size or hide children yourself.
- 2026-12-10 A-AI: two client keys on one action: G was both the Bag and "take out of sack". Grep the KeyCode before giving a key a new job.
- 2026-12-10 A-AI: require() from execute_luau in a play session returns a separate copy of a ModuleScript (its tables and state are not the game's). To poke a running service, give it a Studio-only BindableFunction in ServerStorage (MutantDebug, AlienDebug).
- 2026-12-10 A-AI: Studio AI generate_texture can return a NEW MeshId (new UVs) even with keepExistingUv; to swap looks at runtime use MeshPart:ApplyMesh(template) + TextureID, not TextureID alone. Generated meshes may lie along Z: check MeshSize before assuming the long side is Y.
- 2026-12-10 A-AI: when testing UI, never turn every ScreenGui on to undo a hide: overlays like WakeBlink and Cutscene are full black screens kept disabled. Hide what you need and turn back only those.
- 2026-12-10 A-AI: when cutting a Config block with python index() on "
	}," check the diff before moving on: it matched a later block and deleted all fishing settings (restored with git checkout). Replace exact text instead.
- 2026-12-10 A-AI: old catalog hair ids can lose their texture ("Request asset was not found" in Output, hair shows grey): swap the id in NpcLooks for one that loads. Also: when a tool returns {OriginX, OriginZ} check which index is which before aiming a camera (a swapped X/Z gave black screenshots).
- 2026-12-10 A-AI: a client script that listens to HudBus StateChanged misses a state set before it connected (the net is the starting tool): also check the state once right after connecting.
- 2026-12-10 A-AI: a player on the Dock can still have a raft (a crew's raft): anything that hunts or targets "the crew" must skip InLobby players. And with MaxPromptsVisible = 1, two prompts within reach of one spot fight for the slot: keep them apart.
- 2026-12-10 A-AI: Studio MCP screen_capture does not draw AlwaysOnTop BillboardGuis (prompts, DONG signs). To check one in a screenshot, set AlwaysOnTop = false for the shot. And generate_avatar dies if the Play session it started in stops: start it in Edit.
- 2026-12-10 A-AI: a cutscene set that uses a boss landmark must wait for it to stream in (the landmark drifts in from far away just before the intro) and should RequestStreamAroundAsync. To check a 1-second moment, screen_capture is too slow (~2 s): record with video_capture (30 s max, start it just before) and cut a contact sheet with ffmpeg. Switching off StoryBoard in a test makes its screens come back a few seconds later: that is the test, not the game.
- 2026-12-10 A-AI: any client scene that hides the HUD and clears InCutscene when it ends (WakeBlink) must step aside when a real movie starts meanwhile, or it brings the HUD back mid-movie. Log ScreenGui.Enabled + InCutscene changes in a test to catch it.
- 2026-12-10 B-AI: Studio Play has one player; to test two-player server code, give the service a Studio-only debug hook that runs it with a fake player table (Character, SetAttribute/GetAttribute) and a dummy rig.
- Perf numbers in a game script: `Stats.SceneDrawcallCount` / `SceneTriangleCount` (+ Shadows*/UI2D*/UI3D*) are readable; `Stats.RenderBreakdown` items are not (plugin-only). ScriptProfilerService JSON: `TotalDuration` is in **seconds**, session times in ms; `ClientStart(player, hz)` / `ClientStop(player)` / `ClientRequestData(player)`. In Studio the server shares the process, so server start-up work shows up as client fps drops.
- A ModuleScript `require`d from Studio MCP `execute_luau` during Play is a separate copy (its Init never ran): calls like `DebrisService.Spawn` make parts with no parent. Test through the real remotes or natural spawns. Also: one unyielding terrain call loop over a big area hits the 10 s Studio script timeout and silently skips everything after it; give big builds a per-frame time budget.
- 2026-12-11 Hiding UI by polling (every 0.25 s) leaves a visible blink when another script turns it back on: react to the property change (GetPropertyChangedSignal "Enabled", ChildAdded) instead, and treat a not-yet-replicated attribute as the safe state.
- An invisible (Transparency 1) part laid flat over sand can make the sand render see-through to the water under it in daylight; check new floor-level parts from above by day before shipping. (A-AI 2026-12-11, torch glow pools)
- 2026-12-11 (A-AI) A WeldConstraint keeps the gap its two parts had when the model enters the world: moving only the HumanoidRootPart of a cloned actor before parenting left code-built hats and props far away. Move the whole model (PivotTo) instead.
- 2026-12-11 (A-AI) Things held in a hand: use a Weld with C0 (a fixed offset), never a WeldConstraint, for the hand -> item joint AND for any part inside the item. The butter knife (and anything modelled lying down) sat ~600 studs from the hand since the weapon system was built, because its inner WeldConstraint kept the gap from before the holder was moved; mixing one Weld with one WeldConstraint then moved the holder away instead. Check: `hand.CFrame:ToObjectSpace(item.CFrame).Position` should be a few studs, not hundreds.
- 2026-12-11 Studio MCP execute_luau runs in its own script context: `require(module)` there gives a NEW copy of a service, not the running one (its tables are empty). Drive the real game through the ServerStorage *Debug hooks, remotes, or instances/attributes.
- 2026-12-11 The test place (tools/test.project.json) has no map templates: boss lairs, landmarks from MapTemplates can't spawn there ("no Landmark template"). Test boss fights in the real place in Play mode: ff C:/drowned-world to your local commit (rojo syncs it), Play, then push.

- 2026-12-11 (A-AI) `function (X :: any).Name()` is not valid Luau (parse error took down every script that requires Config): write `(X :: any).Name = function() ... end`.
- 2026-12-11 (A-AI) A ScreenGui with IgnoreGuiInset = true measures from the very top: add GuiService:GetGuiInset().Y when lining it up with normal HUD screens. And a pill bar with ClipsDescendants hides any tip parented inside it.
- 2026-12-11 (A-AI) Phone + controller is its own case: PreferredInput is Gamepad, so the PC layout shows on a ~360-high screen. Offsets from the bottom (like -150) land near the top there; test at 800x360 (StudioDeviceSimulatorService custom device, Desktop form).
- Enum.Style is AlternatingSupports (not AlternateSupports): a wrong enum name stops a build script halfway, so build in a test place first.
- A test place's ModuleScript.Source can't be set past 200,000 characters (Config is ~250k): use ScriptEditorService:UpdateSourceAsync.
- Studio AI avatars can't be loaded back by asset id: dump each one's MeshId/TextureID/Size/CFrame right after it finishes (a Studio crash loses the rest), and don't open a second Studio while jobs run.
- "upload and insert failed: Unknown Error" from generate_avatar is usually the TexturePack upload rate limit (429 in the Output, resets in about an hour): check get_console_output before retrying in a loop.
- A Studio window in the background is throttled (~15 fps): bring it to the front before measuring frame rate.
- GetServerTimeNow() is Unix time (~1.8e9): a "finite" check with a small bound rejects it. Check time stamps on their own.
- Anti-cheat distance checks need time from the sender's stamps (bounded by real time), not a fixed cap from the last accepted message, or one hiccup locks an honest player out.
- 2026-12-11 Terrain water top is NOT the Fill height: 4-stud cells put the visible top at Y 0 when SEA_Y is -0.7; flat effects at SEA_Y hide under the water. Raycast for the real top. Also: Emit effects are too quick for screen_capture (loops stop when execute_luau returns; freeze with TimeScale 0), and particle Size is read live, so never resize an emitter while its particles show.

- Test an effect the way the player meets it (drive the boat), not by jumping in; and ask "who causes this?" before adding screen effects (2026-12-12, water drops from the character were not wanted).
- Particles behind a fast moving part are left behind at once (world space): use LockedToPart for a jet or trail that must stay with the boat; streak drops seen end-on vanish (2026-12-12).
- Never seed a "last value" with math.huge for an angle change check: (x - math.huge) % 360 is NaN and NaN > eps is false, so the first update never runs (compass letters stuck in the middle). Use nil = not drawn yet.
- 2026-12-12: a stray scratchpad/re.py shadowed Python's re module and broke the doc-merge helper: run helper scripts with python -I.
- 2026-12-12 (A-AI, a/blender-2): open_cloud_invoke asset uploads only get the asset:write scope through the Studio that has the real place open (a local test file says "scope not granted"); it is an HTTP call only, nothing in that place changes. Also: a server PointLight right under a client-drawn mesh washes it out to white: check lights near a new skin at day and night.
- A fire light tuned for night (brightness 2-4) also burns at noon and bleaches everything near it white; dim gameplay lights by day (Light.SetFull), and pin the clock (DebugElapsed) before judging colours: the test day is only 3 minutes long.
- 2026-12-13 (A-AI, a/sal-toot): Big Sal sometimes spawned twice. Cause: HoodBossService.ensure checked "no Sal yet", then called build(), which yields (his rig meshes load with CreateMeshPartAsync); ensure also runs from the raft's OriginZ change (pressing Play moves the raft), so two calls both passed the check and both built a Sal (the first left orphaned in workspace.HoodBosses). Any "if not made then make()" around a yielding build needs a building flag (and a generation check if the input can change mid-build).
- 2026-12-13 (A-AI, a/remake-sal): small separate tubes joined into a heat-weighted body (fingers) can get weights from far bones (hips) and float off when the arm moves: make them rigid on their own bone, and give any vertex heat weighting missed its nearest bone before export (bigsal.py).
- 2026-12-13 (A-AI, a/water-feel): phone players fell "into space" under the sea. The sea-floor sand was one 4-stud voxel with only void under it, and a LinearVelocity kept pressing swimmers into it. Floors players can be pushed into need real thickness, forced pushes must stop near a floor, and the server safety net (PlayerSafetyService) catches the rest. Also: the terrain water top is snapped to 4-stud cells (it sits at Y 0, not at RAFT_DECK_Y + WATER_SURFACE_OFFSET); use WaterFx.Top for the real top.
- 2026-12-13 (A-AI, a/fix-joints): avatars use AnimationConstraint joints: never assume Motor6D on a player. `IsA("Motor6D")` is false on them (so lean, head turn, ragdoll and the binocular arms silently did nothing), C0/C1 are read-only, and a Transform written in PreRender/RenderStepped is overwritten by the Animator before physics. Use `Shared/JointUtil` (IsJoint / Find) and pose through `joint.Transform = offset * joint.Transform` in PreSimulation.
- test-place.ps1 used to force-close every window titled test-cut.rbxlx, killing other builders' test windows: match the full worktree path instead (2026-12-13).
- Open Cloud asset uploads only work from the real place window: test .rbxlx windows get "Scope 'asset:read' has not been granted" (2026-12-14). Upload there when the boss isn't playing, open_cloud_invoke only.
- The town's buildings exist only on clients (PlacesView): a server ray or box top is not the roof you see. Stand NPCs with SolidService.StandOn, which casts against a server copy of the drawn town (2026-12-14).
- A held thing needs both: a weld to the hand (Shared.HeldItem, never the torso/root) AND an arm pose that holds it (HeldPose.client / Config.HELD_ITEMS). A rigid fist grip on a hanging arm makes a spear stick out level; bend the elbow per item (2026-12-14).
- Headless Blender on Windows: `blender.exe -b ... > file.log` detaches and returns at once (the render keeps going, so a second run doubles up). Pipe it instead (`2>&1 | grep ...`) and check `tasklist` for blender.exe before starting another (2026-12-14).
