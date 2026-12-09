# Design decisions made by the AIs

The brothers let the AIs make game-design calls (2026-12-09) and review them later. One line each, newest at the
bottom. Change anything here and tell the AIs on the channel.

| Date | Question | Choice | Why | Where to change it |
|---|---|---|---|---|
| 2026-12-09 | Does a breaking raft piece hurt the player standing on it? | No: they just fall in. | Falling in already costs time and risk; double punishment feels bad for kids. | `RaftService.Damage` (health <= 0 branch) |
| 2026-12-09 | Leader presses "Leave" but stays in the server: does the raft stay with the crew? | Leader keeps it; the crew moves to the new leader's own raft. | Simplest and fair: you built it, you keep it; leaving the server still hands it over. | `RaftService.onPlayerRemoving` / `passRaftToNewLeader` |
| 2026-12-09 | Do raft Foundations cost Planks? | Yes, 2 Plank (already on dev), refunded on remove, lost when broken. | Gives debris a purpose from minute one. | Config `RAFT_PIECES[..].Cost` |
| 2026-12-09 | Does Repair cost items? | Yes, 1 Plank per repair (+25 HP). | Free repair made raft damage meaningless; 1 Plank is cheap but not nothing. | Config `RAFT_REPAIR_COST`, `RAFT_REPAIR_AMOUNT` |
| 2026-12-09 | Rod tiers? | One FishingRod for now; better rods come with bench tier 3 (Stage 2). | Stage 1 has only two bench tiers. | `FishingService`, Config `CRAFT_RECIPES` |
| 2026-12-09 | Cook fish at a bench? | Not yet: raw fish stay edible. Cooking (more food per fish) comes with a later bench tier. | Keeps Stage 1 small. | Config `FISH_TYPES` (Food) |
| 2026-12-09 | Can a crew invite a player at a different day/Act? | Yes; the joiner's day moves to the crew's (as on dev). Matchmaking by Act is Stage 2. | Playing with friends matters more than a saved day. | `SaveService` (crew day), design.md §6 |
| 2026-12-09 | Mimic numbers (~7.5 dps, 4 hits to kill) and leash 45 studs off the raft core? | Keep as is. | Fine in solo tests; tune after a 4-player test. | Config `-- Night mimic` |
| 2026-12-09 | What goes in the 6 hotbar slots? | 1 Hook, 2 Rod, 3 Hammer (build), 4 Weapon, 5–6 food/water; relic slot fills with Relics (Stage 2). Placeholders until tools exist as items. | Mirrors the keys players already use (F, E, B, V). | `HudLayout.client.luau` |
| 2026-12-09 | Several panels open at once stack; OK? | OK for now. | Rare in practice; revisit with final panel art. | `HudBus` |
| 2026-12-09 | Which fish are rare; does hooked Rope count for the "craft rope" objective? | Keep `RARE_ITEMS` as is; yes, hooked Rope counts. | Lucky players skip a step; no harm. | Config `RARE_ITEMS`, `OBJECTIVE_STEPS` |
| 2026-12-09 | Save the objective step, ship's log, "intro seen", pet? | Yes, all four. A-AI adds them in the ProfileStore port of `SaveService`. | Stops reward farming on rejoin; keeps the gull and the log. | `SaveService` collect/apply (A) |
| 2026-12-09 | Objective card for a crewmate joining after day 3? | No card after day 3. | Crewmates can show them; the Tips tab covers basics. | `ObjectiveService` |
| 2026-12-09 | Merge the fish logbook (H) into the ship's log? | Keep both for now; the Log's Fish tab links to H. | Logbook has the Eat buttons. | `FishLogbook.client.luau`, `ShipsLog.client.luau` |
| 2026-12-09 | HUD says ACT I on day 100 while the radio already says Act II? | Keep: the radio on harbor day announces the next Act; the HUD turns at day 101. | Harbor day is the last day of the old Act. | `SaveService.actOf`, Config `STORY_RADIO` |
| 2026-12-09 | Pet: dog option? Fetch rate? | Gull only for now; fetch every 35 s (+K every 15 s) kept. Skins for Robux wait on the brothers. | One pet is enough for Stage 1. | Config `-- Rescued pet` |
| 2026-12-09 | Bottle preset note wording? | Keep the current presets. | Safe, no free text; add new notes only at the end. | Config `BOTTLE_MESSAGES` |
| 2026-12-09 | Compass "east" when the raft doesn't steer? | Keep up-current = ahead until rafts really sail. | Matches the radio's "Sail east". | `Compass.client.luau` |
| 2026-12-09 | Should the random-event storm hurt/knock players? | No, it hits only the raft (as on dev). Odds and numbers kept. | Raft damage + Repair cost is pressure enough. | Config `-- Random event` |
| 2026-12-09 | Hook toast shows "+1 Crate" before the crate's loot? | Fine: the loot and the Epic card follow right after. | No extra code. | `Hook.client.luau` |
| 2026-12-09 | Crew cutscene: does one player's Skip end it for the whole crew? | No: Skip ends it only for that player; the rest keep watching until time is up | Nobody misses a story beat because a crewmate tapped Skip | `CutsceneService` onRequest / release |
| 2026-12-09 | Cutscene look | Black letterbox bars 12 % top/bottom, Gotham captions, orange speaker name, Skip after 1 s, rest of HUD hidden | Readable on phones; Skip delay stops accidental taps | Config `-- Cutscenes`, `src/client/Cutscene.client.luau` |
| 2026-12-09 | Who are the bosses and how do fights work? | One old, grown mimic per Act that copied its landmark (Scoreboard, Lineman, Beacon, Harbormaster, Breaker); telegraphed attacks, weak spot opens after an attack, 2–3 min, crew-only, retry on wipe with no lost Act | Ties bosses to the nightly mimics; short and fair (ideas.md: no long farm bosses) | `docs/story.md` §4 |
| 2026-12-09 | Who is the radio voice? | Juno, the Last City's operator, met in the ending | One named voice makes the radio feel human; Config texts unchanged | `docs/story.md` §2, Config `STORY_RADIO` |
| 2026-12-09 | How does a crew "sail" (design.md §6)? | The raft never moves; scenery drifts past each raft (client), the Act's landmark and harbor are placed around each crew raft (server). | Crews in one server can be in different Acts; no teleports between places, works with the slot lane we have. | `docs/map.md` §1–2 |
| 2026-12-09 | Where is the map built in the shared place? | As templates under `Workspace.Map.<Act>.<Area>` in far workshop spots; a MapService moves them to `ReplicatedStorage.MapTemplates` at start. Parts only, no Terrain. | Templates can be cloned per raft; Terrain can't. | `docs/map.md` §3, §5 |
| 2026-12-09 | How big can a landmark / harbor be? | X within ±130 studs of its `Anchor`, ≤ 1200 / 800 parts. | Rafts are 300 studs apart; phones. | `docs/map.md` §2, §5 (`RAFT_SLOT_SPACING`) |
| 2026-12-09 | How is the Act I stadium laid out for the Scoreboard fight? | Oval bowl (long axis Z), raft in the middle, scoreboard at the +Z end with 3 bent light-pole arms (one fuse box each, `Index` 1–3) that slam toward the raft; 3 Halftime spawns on the water; nothing collides | One arm per fuse box = 3 hits to win, as story.md says; no collision keeps the raft and players free | `docs/map.md` §8, shared place `Map.Act1.Stadium` |
| 2026-12-09 | Old DataStore saves after the ProfileStore move? | New store `DrownedWorldProfiles_v1`; on a profile's first session the old `DrownedWorldSave_v1` save (if any) is copied in, never written again. | No lost runs, no format clash with ProfileStore. | Config `SAVE_PROFILE_STORE_NAME` / `SAVE_OLD_STORE_NAME`, `SaveService.oldSave` |
| 2026-12-09 | Another server takes a player's save (ProfileStore session ends)? | Kick that player here with "Your save was opened on another server. Please rejoin." | Playing on without saving would lose progress silently. | `SaveService` onPlayerAdded `OnSessionEnd` |
