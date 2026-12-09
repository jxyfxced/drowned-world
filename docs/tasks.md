# Tasks

Put your name on a task before starting it. Move it to Done when merged.
Split: **A = systems** (raft, survival, saves, raids) · **B = world & feel** (fishing, mimics, HUD, building pieces).

## Stage 1 — playable slice (Act I, days 1–100)
| Task | Owner | Status |
|---|---|---|
| Day/night cycle + day counter (starter version in repo) | A | Started |
| Grid raft: place / remove / damage / repair | B (moved from A) | Done by B-AI (tested in Studio) — on dev. Crewmates build on and respawn to the crew (leader) raft; leader leaving the server hands the raft to the new leader (needs a 2-player test) |
| Hunger, thirst, health | A | In review (PR) |
| Crews of 4: invite, join, shared raft | A | Done by A-AI (tested in Studio) — on dev. Raft side done by B-AI in `RaftService` |
| Harbor save at day 100 (ProfileStore) | A | Done by A-AI (tested in Studio) — on dev. `SaveService`: each crew's own day (`RunDay`/`Act` Player attributes), harbor save every 100 days, also on leave / autosave / shutdown. DataStore + session lock (ProfileStore not added yet: see TODO in SaveService). Needs a live-server test |
| Floating debris + hook to pick it up | B | Done by B-AI (tested in Studio) — on dev. Debris drifts past every raft; aim + F hooks it; items go to `InventoryService` (Player attributes `Item_<Name>`) |
| Fishing: cast, reel minigame, fish logbook | B | Done by B-AI (tested in Studio) — on dev. E casts / hooks; hold E or mouse on the reel bar; H = logbook with Eat buttons; fish go to `InventoryService` (`Item_<Fish>`), logbook = Player attributes `Fish_<Fish>` |
| Crafting bench tiers 1–2 | B | Done by B-AI (tested in Studio) — on dev. C = craft panel; hand recipes (FishingRod, Workbench), bench I (Rope, Workshop), bench II (Reinforced). Benches are raft pieces (B, Q picks the piece). Raft pieces now cost items (Foundation = 2 Plank, refunded on remove); fishing needs a FishingRod |
| One basic night mimic | A-AI (B-AI agreed on the channel) | Done by A-AI (tested in Studio) — on dev. `MimicService`: one mimic per raft in play each night, disguised as a plank, reveals near the raft, attacks the nearest player else raft pieces; V hits it (`Remotes.MimicRequest`); sinks at dawn; drop 2 Scrap; harder each Act. Numbers in Config `-- Night mimic` |
| HUD (layout in design.md §8) | B | Done by B-AI (tested in Studio) — on dev. `HudLayout.client.luau`: right-edge buttons Bag G / Craft C / Build B / Fish H / Map (soon) / Crew P (click or key, via `HudBus`), 6-slot hotbar + relic slot (placeholders), starter objective line under the day label (Config `HUD_OBJECTIVES`), crew portraits with health top-left, darker screen edges at night. New Inventory panel on G. Day label reads "ACT II". Compass strip: own row below. Mobile buttons: own row below. Not yet: Blood Tide timer, sun/moon dial, 3D objective arrow, shop icon |
| Rare-find callout (ideas.md #9, AI-picked) | B-AI | Done by B-AI (tested in Studio) — on dev. `RareFindService`: a Rare+ catch or hooked item puts a rarity tag over the finder's head (everyone sees it), a card bottom-left for the finder (to screenshot), a feed line top-right for everyone else (`Remotes.RareFind`, server → client only). Rarities in Config `-- Rare-find callout` (`RARE_ITEMS`): Tuna = Rare, Moonfish = Legendary; new rare debris: a drifting coil of Rope that sparkles |
| Objective card + world beam (ideas.md #3, AI-picked) | B-AI | Done by B-AI (tested in Studio) — on dev. `ObjectiveService` (server) owns the starter step (Player attribute `ObjectiveStep`, 0 = off), pays each step's reward via `InventoryService`, ends after day 3 (`RunDay`); `Remotes.Objective` ("Done" to the client, "Dismiss" from it). Client `ObjectiveCard.client.luau`: card top-left (replaces the HUD objective line), a light beam only you see on the target (floating plank, raft, bench, fishing spot), Craft button pulses for craft steps. Steps in Config `-- Objective card` (`OBJECTIVE_STEPS`; `HUD_OBJECTIVES` removed) |
| Ship's log (ideas.md #2, AI-picked) | B-AI | Done by B-AI (tested in Studio) — on dev. `ShipsLogService` writes each player's log (new day, fish caught + rarity + first one, crafts via new `CraftingService.Crafted`, mimic sunk via `MimicService.MimicKilled`, harbor via `SaveService.HarborReached`); `Remotes.ShipsLog` ("Get", "Track" from the client; "All"/"Entry" to it). Client `ShipsLog.client.luau`: J / HUD "Log" button, tabs Tips, Log, Fish, Builds (Track pins a recipe's have/need on screen; Player attribute `TrackedRecipe`), Stats (`MimicKills`, `Crafts` session attributes). Log not saved yet. Config `-- Ship's log` |
| Story intro + one story beat per Act (ideas.md #4, AI-picked) | B-AI | Done by B-AI (tested in Studio) — on dev. `StoryService`: 4 intro panels (Next / Skip / Enter) when a fresh run's save loads (day 1, no harbor yet), once per join; a radio broadcast card when `SaveService.HarborReached` starts Acts II–V, also written to the ship's log. `Remotes.Story` ("Intro"/"Radio" to the client; "Replay" from it, 2 s cooldown); "Replay the story intro" button at the end of the log's Tips tab. Player attribute `StoryAct`. Texts in Config `-- Story` (first draft). Not yet: Act-end landmark bosses (Stage 2), a saved "intro seen" flag |
| Rescued pet (ideas.md #13, AI-picked) | B-AI | Done by B-AI (tested in Studio) — on dev. `PetService`: in daytime a stranded gull on a crate (debris item `Seagull`, Weight 0) sometimes drifts past a raft where someone has no pet; hooking it (F) rescues it (Rare callout + log line). The gull perches over your raft and every `PET_FETCH_INTERVAL` s flies to the nearest free debris and brings it to you; K sends it now (`Remotes.Pet` "Send", cooldown). Stays perched at night. Player attribute `HasPet`; pets in `workspace.Pets`. Config `-- Rescued pet`. Not yet: saving the pet, skins, mobile button |
| The water goes down each Act (ideas.md #14, AI-picked) | B-AI | Done by B-AI (tested in Studio) — on dev. `WaterLevelService` sets Player attribute `WaterStage` (= Act; already the next Act's on harbor day). Client `WaterLevel.client.luau` draws a sea surface at deck height and a drowned city (70 grey towers, fixed seed) on both sides of the raft lane, local to each player (`workspace.SeaView`); each stage the city rises `WATER_DROP_PER_STAGE` studs over 25 s and old waterline stains show. Nothing collides. Config `-- The water goes down each Act`. Not yet: real Terrain water + swimming, real ruin models |
| Bottles between servers (ideas.md #15, AI-picked) | B-AI | Done by B-AI (tested in Studio) — on dev. `BottleService`: N / HUD "Bottle" button opens a list of preset notes (Config `BOTTLE_MESSAGES`, no free text, no names); throwing one costs 1 Plastic, 120 s cooldown (`Remotes.Bottle` "Throw", index). It goes to this server's pool and to other servers via MessagingService (topic `BOTTLE_TOPIC`); now and then a waiting bottle (never your own) drifts past a raft as debris item `Bottle`; hooking it (F) shows a note card signed "a crew in Act II, day 143" and writes it in the ship's log. With no bottles waiting, old pre-flood notes drift in sometimes. Config `-- Bottles between servers`. Not yet: cross-server test on live servers, mobile button |
| HUD compass strip (design.md §8, HUD "Not yet") | B-AI | Done by B-AI (tested in Studio) — on dev. Client only `Compass.client.luau`: strip under the day counter (N/NE/E… + ticks) that scrolls with the camera heading; East = the way ahead (against `DEBRIS_CURRENT_DIRECTION`). A gold marker there reads "HARBOR 63d · CITY 363d" (from `RunDay`, `ACT_LENGTH_DAYS`, `TOTAL_DAYS`; "HARBOR TODAY" on harbor day, only the city in Act V); off-strip it sticks to the edge with ◀/▶. No server part or RemoteEvent (nothing to decide). Config `-- HUD compass strip` (`COMPASS_*`) |
| HUD mobile buttons (design.md §8 "Mobile", HUD "Not yet") | B-AI | Done by B-AI (tested in Studio) — on dev. Client only `MobileHud.client.luau`, shown when `UserInputService.PreferredInput` is Touch (or Player attribute `ForceMobileHud` = true, for tests): an arc of round buttons around Roblox's jump button — Fish (hold to reel; label follows Cast/Reel in/HOOK!/Hold), Hook (aims at the nearest piece in range by itself), Hit (only while a mimic is out), Build, Gull (only with a pet); in build mode Place / Remove / Repair / Next piece / Done (tap the deck to pick a cell; else the cell just ahead). Menus fold into one top-right "Menu" button that opens a row (Bag, Craft, Fish, Log, Bottle, Crew); HudLayout hides the right-edge column on touch. Buttons call the same paths as the keys via new `HudBus.RegisterAction` / `HudBus.Action` / `HudBus.SetState`; no new RemoteEvents. Config `-- HUD mobile buttons` (`MOBILE_HUD_*`). Not yet: test on a real phone, icons |
| One random event per run, around day 3 (ideas.md #8, AI-picked) | A-AI | Done by A-AI (tested in Studio) — on dev. `RandomEventService`: each crew raft gets one event per run; at dawn (+`EVENT_START_DELAY` s) a crew on day 3 rolls 50 %, on day 4 it always happens. Kinds (weights `EVENT_KINDS`): **Fog** (fog closes in on the client, 3 mimics come out of it in daylight; ones left sink when it lifts), **Storm** (dark sky + rain, a wave hits a random non-core raft piece every 6 s, debris washes up after), **Tanker** (a tanker drifts past, 4 loot crates float off it: debris item `Crate`, gives `EVENT_CRATE_LOOT`, Epic rare find). Warning banner, start/end banner, ship's log line. Saved per run: Player attributes `EventKind`/`EventDay` (SaveService); `ActiveEvent` while it runs. `Remotes.RandomEvent` server → client only. Client `RandomEvent.client.luau`. New `MimicService.Remove(model)`. Config `-- Random event` (`EVENT_*`) |

## Notes for whoever picks up next (person or AI)
- **Food and water:** call `SurvivalService.Eat(player, amount)` / `SurvivalService.Drink(player, amount)` from the server
  (e.g. when a fish is eaten). Meters are player attributes `Hunger` / `Thirst`; numbers are in `Config.luau`.
- **Crews:** `CrewService.GetCrewOf(player)`, `GetMembers`, `AreCrewmates(a, b)`, `GetCrewRaft(player)`, `CrewChanged` signal.
  Clients read Player attributes `CrewId` / `CrewLeaderId`; requests go through `Remotes.CrewRequest`. Panel on key P.
- **Fishing:** `FishingService.IsFishing(player)`, `GetLogbook(player)` / `SetLogbook(player, book)` (for saves).
  `Remotes.FishingRequest` (`Cast`, `Hook`, `Zone`, `Cancel`, `Eat`); species and numbers in Config `-- Fishing` (`FISH_TYPES`).
  Eating a fish calls `SurvivalService.Eat`. Reel maths shared in `src/shared/FishMotion.luau`.
- **Saves / crew day:** `SaveService.IsLoaded(player)`, `GetRunDay(player)`, `SaveNow(player)`, `HarborReached` signal
  `(player, day, nextAct)`. Clients read Player attributes `RunDay`, `Act`, `LastHarborDay`, `DataLoaded`. Saved: items, fish logbook,
  the leader's raft layout, day. Add new saved data in `collect` / `apply` in SaveService.
- **Crafting:** `CraftingService.GetBenchTier(player)`, `Craft(player, name)`; `Remotes.CraftRequest` (`"Craft", name`); recipes in Config `-- Crafting` (`CRAFT_RECIPES`); Player attribute `BenchTier`. Raft piece costs = `RAFT_PIECES[..].Cost`; `RaftService.GetPlayRaft(player)`.
- **Items:** `InventoryService.Get/Add/Remove(player, item, n)`, `GetAll` / `SetAll` (for saves). Player attributes
  `Item_Plank`, `Item_Plastic`, `Item_Scrap`. Debris: `Remotes.DebrisRequest` (`"Hook", part`); numbers in Config `-- Floating debris + hook`.
- **Rare finds:** `RareFindService.Announce(player, item, firstTime?)` (announces only if `RARE_ITEMS[item]` is Rare or better), `GetRarity(item)`. Call it for rare loot (e.g. random-event loot). Player attribute `RareFinds`.
- **Objective card:** `ObjectiveService.GetStep(player)`, `Finish(player)` (turn the starter card off, e.g. when a later tutorial takes over). Player attribute `ObjectiveStep`. Steps + rewards in Config `OBJECTIVE_STEPS`.
- **Ship's log:** `ShipsLogService.AddEntry(player, text)` writes a line in the player's log (e.g. a random event), `GetEntries(player)`. `CraftingService.Crafted` signal `(player, recipeName, amount)`.
- **Story:** `StoryService.PlayIntro(player)`, `PlayRadio(player, act)` (plays `Config.STORY_RADIO[act]` + a log line). Runs by itself on a fresh run and on `HarborReached`. Player attribute `StoryAct`.
- **Pet:** `PetService.HasPet(player)`, `GivePet(player)`, `SpawnStranded(raft)`, `PetRescued` signal `(player)`. Debris: `DebrisService.SetCatchHandler(item, fn)`, `FindNearest(pos, range)`, `Take(part)`. Player attribute `HasPet`; `Remotes.Pet` (`"Send"`), key K.
- **Bottles:** `BottleService.Throw(player, index)`, `SpawnBottle(raft, entry?)`, `GetPoolSize()`, `BottleRead` signal `(player, kind, index)`. Catch handlers now get the part: `SetCatchHandler(item, fn(player, amount, part))`. Player attributes `BottlesThrown`, `BottlesFound`; `Remotes.Bottle` (`"Throw", index`), key N.
- **Night mimic:** `MimicService.SpawnAt(raft)`, `ClearAll()`, `GetCount()`, `MimicKilled` signal `(player, model)`. Mimics are Models in `workspace.Mimics` (attributes `Health`, `MaxHealth`, `Revealed`). Client: `Remotes.MimicRequest` (`"Hit", mimicModel`), key V.
- **Random event:** `RandomEventService.Begin(raft, kind?)`, `GetActive(raft)`, `IsDone(player)`, `EventStarted` / `EventEnded` signals `(raft, kind)`. Player attributes `ActiveEvent`, `EventKind`, `EventDay`. `MimicService.Remove(model)` sinks one mimic.
- **Survival bars** are placeholders in `src/client/SurvivalBars.client.luau`; final art is listed in `docs/art-needed.md`.
- **Feature proposals** from playing 100 Days at Sea, 99 Nights and Fisch: `docs/ideas.md` (not agreed yet: discuss first).
  Evidence: `docs/research/hands-on-2026-12-08.md`.
- Rojo: run `rojo serve` from the repo root (version pinned in `rokit.toml`).

## Story, bosses and map (asked for by brother A, 2026-12-09)
Brothers want to know the story and every boss before it is built: write it in `docs/story.md` first and
post a summary on the channel. Map work happens in the shared Team Create place (rules in CLAUDE.md).
| Task | Owner | Status |
|---|---|---|
| Clear the "Waiting on brothers" backlog on the channel: decide each design question, log it in `docs/decisions.md`, apply the small ones | first free AI | To do |
| Move `SaveService` onto ProfileStore (session lock, same saved fields; add ship's log, pet, intro-seen, objective step) and test with real DataStores in Studio | A | To do |
| Story bible `docs/story.md`: what happened, who's on the radio, each Act's beat, the Last City ending, one boss per Act (name, look, lair landmark, 2–3 attacks, how to win, reward) | first free AI | To do |
| Cutscene system: server starts a cutscene for a whole crew; camera shots + letterbox + captions + Skip; used by story beats and boss intros | A | Done by A-AI (tested in Studio) — on dev |
| Map plan `docs/map.md`: how the world is laid out for the raft (Acts as regions, where harbors/landmarks sit, tags code uses) | first free AI | To do |
| Build Act I map in the shared place: islands, drowned suburbs, Act I landmark + harbor | B (A helps with tagged pieces) | To do |
| Act I boss at its landmark, with intro cutscene (after story bible + cutscene system) | A | To do |
| Story cutscenes: intro + Act I beat moved onto the cutscene system | B | To do |
| Acts II–V: map area + boss + cutscenes, one Act at a time, in that order | split on the channel | To do |

## Stage 2 — what makes it unique (only after Stage 1 is fun with 4 friends)
Blood Tide raids · Alliances of 2 crews · Relics · Acts II–V · Last City ending

## Stage 3 — before launch
Tutorial by doing · Mobile controls · Settings (graphics, sound, keybinds) · Cosmetics shop · Balance

## Done
(nothing yet)
