# Study: objectives, look, exploration, markers, story pickups (A-AI helper, 2026-12-10)

Web research (guides, wikis, official Roblox docs, DevForum) plus our own earlier notes (`hands-on-2026-12-08.md`,
`hands-on-2026-12-09-99nights.md`, `study-99nights.md`, `study-lobbies-classes.md`, `study-look-ui-vibes.md`,
`videos-2026-12-10.md`). Things already in those files are only referenced here, not repeated. Own words; "(?)" =
unsure (guides disagree or only one weak source). Sources at the bottom.

---

## 1. OBJECTIVES: how the hits tell you how to beat the game

| Game | Where on screen | Lines at once | Example wording / shape | Count shown | Points to target | Reward | Chain first minute → win |
|---|---|---|---|---|---|---|---|
| **99 Nights** | Big promise in the intro ("99 nights", "4 kids"). Day number top. A **Missing Kids board** at camp (a world object, not a HUD list) | 1 active kid at a time | Poster per kid; after rescue the line becomes "Find [Kid]'s trinket to befriend them". Rescue toast: "A Missing Child has been rescued" + days added | Posters 4 on the board; the fire-level bar "level 3 progress: 46/100" floats over the fire only when near | Tap a poster → **one red arrow** on screen toward that kid; a crafted compass shows the kid's face too; a **crying sound** from the cave | Each kid adds days to the day multiplier (+2/+3/+4 reported), diamonds, badges | Chop → feed fire → fire level unlocks next poster (fire 2–3, 4–5, 5–6, 6) → rescue → … → night 99 (kids are optional, the 99 nights is the real goal) |
| **Dead Rails** | One number: the train's distance (m). No quest list | 0 lines | Goal is "reach 80 km"; the end town has a **bridge crank** you turn, then a defence wave until it's down | The odometer IS the count (x / 80,000 m) | The track itself (one direction only). Towns ~every 8–10 km are visible milestones; Fort/Castle/Prison are big silhouettes beside the track | Bonds (meta currency), class unlocks, badges | Fuel train → ride → stop at towns (loot, sell) → optional landmarks (Castle ~38 km, Fort ~60 km) → 80 km fort → lower the bridge → survive the wave → win. Only **one ending** |
| **Grow a Garden** | **Tutorial banner at the top** | 1 line | "Talk to Sam!" → buy Carrot seed → plant on your plot → wait → "Collect" → sell to Steven | No | On-screen prompts (Talk / Collect) at the right object; no arrows reported | Badge "Your first carrot!" + profit (20¢ spent → 62¢) | Whole tutorial = one full loop (buy → plant → harvest → sell) in ~1 min, then the banner goes away |
| **Fisch** (ours 12-08) | Card "Catch a fish · Step 1/9" + **tall light beam** in the world + green circle on the dock; white dashed path markers uphill; zone name banner on entering an area | 1 line | "Catch a fish" | "Step 1/9" | Beam + circle + dashed path | Starter rod/coins | 9 short steps, each one action |
| **100 Days at Sea** (ours 12-08 + video) | Objective card **top-left** (icon + thin bar, no box) + big yellow line centre-top for new steps; top-centre `??? 0/11 · DAY 1 · ☠ 0/3` | 1 main + the hidden counter | Bonfire-first ("level the bonfire" is the real first goal in every guide) | `0/11` multiplier sources, names hidden | Glowing yellow path on the raft (tutorial) | Pearls, day multiplier | Harpoon junk → bonfire → raft → radio finds survivors → rescue → islands/bosses → day 100. Players still missed the 11 hidden goals (no hint per item) |
| **DOORS** | No list. Door number on each door (1→100). The "Guiding Light" highlights a missing key/fuse and then where it goes, only when you're stuck; after a death it gives a tip about what killed you | 0 (help appears only when stuck) | Short death tips, more exact each death | Door number | Highlight glow on the item, then on the lock | Knobs, badges | Go through doors to 100 |
| **A Dusty Trip** | Distance in metres | 0 | "Go the distance" | metres; checkposts mark ~7,500 m etc. | The road | Badges at distances (~20 km = top badge) | Drive, fix car, refuel, keep going |

**What they share**
1. **One promise you can count**: 99 nights / 4 kids / 80 km / door 100. It sits on screen all the time as one number.
2. **One active step at a time** (Grow a Garden, Fisch, 100 Days). Never a list of 5.
3. **The step names an action + a thing** ("Talk to Sam", "Catch a fish"), 2–4 words.
4. **A count when there is more than one** (Step 1/9, 0/11, 46/100). Ticks give small wins.
5. **Something in the world points**: a beam (Fisch), a path line (100 Days), a red arrow (99 Nights), a glow on the
   object (DOORS), a sound (crying kid). The 99 Nights devs said arrows alone got ignored; moving the NPC closer and
   a big "!" over it worked (our 12-08 video notes). So: **beam/glow on the target first, screen arrow second.**
6. **A reward pop every step** (badge, coins, days). The first loop ends in under a minute with a visible win.
7. **The chain to the win is made of the core loop**, not extra quests: fuel the fire → it unlocks the next goal.
   Optional big goals (kids, multipliers) hang off it and say why they matter ("+3 days", "×2").

### Recommended objective chain for us
- **Top-centre, always:** the run promise: `Day 3/100` + `🛟 1/4` (survivors this Act). Nothing else up there.
- **Top-left card, one line:** icon + **4–6 words, imperative, a thing a kid can see** + count if >1. A thin progress
  bar under it (100 Days style). When done: tick, a short sound, the reward flies to its counter, next line slides in.
- **In the world:** a tall soft beam (thin Neon cylinder, ~0.8 transparent, objective colour) over the target, plus a
  glow on the object; a screen-edge arrow only when the target is off-screen. Beam hides within ~15 studs.
- **Hint after 30 s stuck:** the line pulses and a 3-word helper appears ("Look for glow!"), DOORS Guiding-Light style.
- **Wording rules:** start with a verb (Hook, Feed, Build, Catch, Eat, Sail, Find, Save, Beat); no numbers except the
  count; no names of systems ("core", "tier"); one thing per line.

Example chain (first 5 minutes → Act → win), each line ≤ 6 words:
1. `Hook floating junk  0/5`
2. `Feed the campfire  0/3`
3. `Build a raft floor  0/2`
4. `Catch a fish`
5. `Cook it on the fire`
6. `Eat to fill up`
7. `Get ready: night is coming` → `Survive the night` (mimics come for the fire)
8. `Sail to the water tower` (first landmark; beam on it)
9. `Find the radio`
10. `Save the survivor  0/1` → then the Act line `Save survivors  1/4`
11. `Beat the harbor boss`
12. Repeating Act lines: `Sail on to the next town`, `Save survivors  x/4`, `Beat the boss`, finally
    `Reach the Last City  Day 97/100`.
Rewards per line: small (Pearls/scrap) for 1–7, a day bonus ("+1 day ×") for survivors, a badge + cutscene for bosses.

---

## 2. COLOUR / SATURATION / LIGHTING

How saturated are they? (Full table in `study-look-ui-vibes.md` §1.) In short: only **Grow a Garden** is the
"very saturated toy" end (bright, flat, low contrast, mostly day). **99 Nights** has a few very strong colours (lime
grass, orange fire) but grey fog and dark trees calm it; night is purple-indigo, and the fire circle stays fully
coloured. **Fisch** is mid saturation with real shadows and materials. **Dead Rails** is warm sepia, low-mid
saturation, high contrast, very dark nights where train lights matter. **Forsaken/DOORS/Pressure** are low
saturation, dark. So the survival hits get their colour from **a few chosen things** (fire, water, loot, signs), not
a global boost, and their nights are genuinely dark outside the light.

What the docs/forum say about numbers:
- DevForum: ColorCorrection Saturation and Contrast **+0.1 (at most +0.2)** is the usual "nice" tweak; Contrast near 1
  is "deep fried". Saturation -1 = black and white.
- Official Roblox outdoor tutorial: Atmosphere `Density 0.272`, `Haze 1`; campfire **PointLight `Range 48`,
  `Brightness 2`, `Color 255,179,73`, Shadows on**; evening Ambient = OutdoorAmbient = purple `156,136,176`.
- Atmosphere only shows with a custom Sky (not the default). Decay/Glare do nothing unless Haze > 0.
- PointLight Range caps at 60 studs; Brightness raises intensity near the centre, not the radius.
- DevForum horror tip: dark grey (not 0,0,0) ambient + low brightness; pure black ambient is "too dark".

**Where we are now (Config `LOOK_KEYS`)**: day `Sat 0.28`, dusk `0.32`, night `0.24`; night `Ambient 92,90,150`,
`Outdoor 132,128,196`, `Exposure 0.7`. That night is brighter than the hits' and almost as saturated as day, so the
campfire doesn't matter visually, and day Sat 0.28 is the "toy" look the brothers complained about.

### Recommended numbers (starting values, tune by eye in the test place)
| Field | Day | Dusk | Night |
|---|---|---|---|
| ColorCorrection Saturation | **0.10–0.12** | 0.15 | **-0.05 to 0.0** |
| ColorCorrection Contrast | 0.15 | 0.12 | 0.12 |
| ColorCorrection Brightness | 0 | 0 | 0 |
| Lighting Brightness | 3 | 2.2 | 0.8–1.0 |
| ExposureCompensation | -0.05 | 0.1 | 0 to 0.2 |
| Ambient | 80,88,100 | 110,80,90 | **40,40,78** |
| OutdoorAmbient | 128,136,150 | 170,120,110 | **72,70,128** |
| Atmosphere Density | 0.30 | 0.34 | 0.36–0.40 |
| Atmosphere Offset | 0.25 | 0.2 | 0.15 |
| Atmosphere Haze | 1.2 | 2.0 | 1.2 |
| Atmosphere Glare | 0.2 | 1.5 | 0 |
| Bloom (Intensity / Size / Threshold) | 0.35 / 24 / 1.8 | same | 0.5 / 24 / **1.3** (fire, lanterns, glowing loot bloom) |

Night stays indigo (art-style rule 4), never black: silhouettes and the water surface stay readable with
OutdoorAmbient ~72,70,128.

**Keep the camp readable at night (how 99 Nights does it):** a big warm light whose radius is *larger* than the
safe zone, so the safe ground is fully lit and coloured and the dark starts just outside.
- **Campfire PointLight:** `Range = min(60, SafeRadius + 14)` (our safe radius 26 + 3/level → 40–60 studs),
  `Brightness 2.5` (3 at night peak), `Color 255,170,80`, `Shadows = true`. Flicker: Brightness ±0.3 and Range ±1
  every 0.1–0.15 s on the client.
- A second small light: `Range 12, Brightness 4` in the flames for the hot core glow (blooms with Threshold 1.3).
- **Light ring:** a thin flat ring on the deck/water at the safe radius (Neon, warm orange, Transparency 0.7, or a
  ring of small lanterns); fades in at dusk. Kids see "inside = safe" without text.
- Lanterns on the raft: `Range 16–20`, `Brightness 1.5–2.2` (ours 2.2 is fine), warm yellow.
- Glowing things at night (from 99 Nights' ponds): loot and the beam keep a faint Neon/emissive so they can be found.

---

## 3. EXPLORATION: what makes places worth looking around

What the hits do (beyond loot):
- **Big silhouettes beside the route** (Dead Rails: castle, fort, Stillwater Prison "hard to miss", Tesla Lab;
  99 Nights: tall watchtower, giant hollow log, through the fog). You decide to stop because you *saw* it.
- **Verticality and a top spot**: the watchtower (5 flashlights at the top), prison "Tower" section with the best
  gear, Raft's Radio Tower climb. The top usually holds the reward and a view.
- **Interiors with sections**: Stillwater has 4 parts (Minimum, Death Row, Maximum, Tower); strongholds are 3 floors;
  Raft's Vasagatan is a ship you walk through deck by deck.
- **Evidence-style storytelling**: Dead Rails puts dated newspapers in the first town (illness, looting, martial law,
  a cure rumour), wanted posters, telegrams at the fort ordering to hide "Agent-15" barrels, and lab notes that
  explain the plague. Raft puts 5–11 notes per story island + a whiteboard with the next island's coordinates, and an
  achievement for finding all notes there. Pressure hides ~40 numbered documents (memos, logs, rosters, incident
  reports) in desks and lockers. The notes answer "what happened here" and point to the next place.
- **Secrets / small set-pieces**: 99 Nights' Noseless Snowman (find the carrot), Ice Temple badge, Big Tree you revive,
  hedge maze; sound cues (crying kid in a cave).
- **Random layout but fixed "always there" places** (99 Nights ~72 locations from a seed; 100 Days: survivor islands,
  radio towers, oil rigs always spawn, others vary).

### 10 location-dressing ideas for a flooded Gulf-coast beach town (simple parts)
Each place gets: 1 tall silhouette, 1 climb, 1 small interior, 1 story vignette (3–5 props that show what happened),
1 reward spot. Follow `docs/map.md` §9 (real town plan) and one water line.
1. **Water tower**: town name painted on the tank, ladder up the leg, a catwalk ring. On top: a survivor's camp
   (sleeping bag, empty cans, a flare gun, a day-tally on the tank "IIII IIII"). Best view of the town = good place
   for the first objective.
2. **Lighthouse**: a slow rotating beam at night (a part cone + SpotLight) visible from the whole sea = night
   compass. Spiral stairs inside, keeper's logbook with dated entries before the flood.
3. **Church steeple**: only the steeple and roof above water; "SOS" painted on the roof; a bell you can ring
   (sound, scares mimics a little?); floating pews and hymn boards inside the flooded nave below.
4. **Gas station**: canopy half under water with the price sign frozen ("$3.19"); marquee letters "CLOSED –
   EVACUATE"; car roofs as stepping stones; a fuel-can stack = loot spot.
5. **Elementary school**: 2nd-floor classroom above water, desks pushed into a barricade, chalkboard "BUSES TO THE
   STADIUM 3PM"; half-sunk yellow school bus in the lot; kids' crayon drawings of crates with eyes (mimic
   foreshadowing, like 99 Nights' deer drawings).
6. **Boardwalk + rides**: tilted Ferris wheel (top gondolas above water to climb into), a coaster track you can walk
   along, prize booth with plush prizes, "HIGH TIDE FESTIVAL" banner with a date.
7. **Motel**: "VACANCY" neon that flickers at night (a landmark), 2-floor outside walkway, one door open with a
   barricade, a note on the bed, a pool full of seawater and debris.
8. **Fishing pier + bait shop**: tide board with the last tide written in, fishing rods on racks, "NO SWIMMING" sign
   with the water up to its top (shows how deep the flood is). Under the pier: a secret sunken lockbox.
9. **Emergency billboard / radio mast**: "EVACUATION ROUTE →" signs pointing toward the Last City, an emergency
   broadcast banner with a date, a mast you climb to fix the radio (ties to the "Find the radio" objective).
10. **Rooftop shelters** (between landmarks): spray paint "HELP 3 INSIDE" or "WENT NORTH 6/14", a car on a roof, an
    abandoned half-built raft = someone else's failed escape. Cheap, many, each one a tiny story.
Extra cheap touches: **flood line stains** on every wall at the same height, floating lawn chairs/coolers/beach balls
(belong in a beach town), street signs sticking out of the water with real-sounding names.

---

## 4. MAP MARKERS: how many at once?

- **99 Nights:** one red arrow for the one kid you picked on the board; the map (M) shows only revealed ground
  (fog-of-war grows with fire level) and landmarks you've seen. Not a list of markers.
- **Fisch:** one beam for the current step; zone banners when you arrive; no marker list on the compass bar.
- **100 Days at Sea:** compass strip + `??? 0/11` as a **counter**, not 11 markers (names hidden). Players still missed
  them, so a hidden thing needs one hint each (radio, poster), not a marker each.
- **Dead Rails / A Dusty Trip / DOORS:** no markers at all; the route is the guide, landmarks are seen with your eyes.
- Compass design advice (BetterHud, Unreal/Unity compass kits): **cap the number of visible markers** (rank: tracked
  goal > priority > distance), **fade by distance**, hide the bar when nothing relevant is near.

### Rule for us (we show ~10 "?" now: too many)
- **Max 3 icons on the compass at once:**
  1. The **current objective** (always, big, objective colour, with distance "120 m").
  2. Up to **2 nearby discovered-but-not-visited places** (small, white), only within ~400 studs.
- **Undiscovered places show nothing.** A place becomes "discovered" when you see it (in camera view within ~350
  studs), hear its radio hint, or read a clue about it; then a small "?" appears for it. Visited = it leaves the
  compass (stays on the big map with its name).
- Survivors/clues use a counter (`🛟 1/4`) plus one hint each (radio line, MISSING poster), never a marker each.
- The tall landmarks (water tower, lighthouse beam, motel neon) are the real navigation; the compass is the backup.

---

## 5. ONE-TIME STORY PICKUPS (posters, notes, logs)

- **Pressure:** documents spawn randomly in desks/lockers each run; a pickup is **saved to your account forever**;
  already-collected ones keep spawning; a lobby collection menu shows them numbered 01–41; a badge for all.
- **Raft:** notes sit at fixed spots on each story island; **"Historian" achievement per island** for finding all
  notes there (Radio Tower 5, Vasagatan 11, Balboa more). Achievements are per player (Steam); whether a note picked
  up by a friend counts for you is unclear (?).
- **Dead Rails:** newspapers/telegrams/notes are fixed props you read in place (no collection count found).
- **99 Nights:** story goals (kids) are **per run, shared by the crew**: one rescue counts for the whole server; the
  board is in the world.

### Recommendation
- **Story clues (MISSING poster, bulletin, radio log):** reading is **per player, saved forever** (Ship's Log entry,
  `Clues 3/12` in the log, silhouette + `???` until found). When one player opens it, **everyone within ~30 studs
  gets it too** (the crew reads it together; a short toast "New clue!" for each). The prop **stays in the world**;
  for players who already have it, it loses its glow (no farming, no confusion).
- **Run goals (survivors rescued, bosses beaten):** **per server/run, shared by the crew**, counted on the HUD
  (`🛟 1/4`), reset each run (Raft/99 Nights style).
- **Per-place completion:** a small badge per area ("Harbor Historian: all 4 clues") gives explorers a reason to look
  around (Raft).
- Each clue is **dated evidence** (CLAUDE.md story rule) and **points to the next place** (Raft's whiteboard
  coordinates; Dead Rails' newspapers → the cure rumour), so reading it is also navigation.

---

## Sources
- 99 Nights: allthings.how (rescue and befriend all four kids), propelrc.com (missing kids 2026: board, posters,
  compass face, crying sound, fire levels), sportskeeda.com (missing kids guide; Squid Kid poster at fire 5),
  pcgamer.com (missing kid locations), roonby.com / deltiasgaming.com (daily quests), rblxguide.com (locations,
  map locations guide: 72 locations, watchtower, biomes), plus our hands-on 12-08 / 12-09 and study-99nights.md.
- Dead Rails: gamezebo.com (endings: one ending, bridge crank, final wave; map), droidgamers.com (ending guide;
  lore guide: newspapers, Tesla notes, wanted posters, telegrams), sportskeeda.com (80,000 m checkpoint),
  progameguides.com / bloxodes.com (landmark locations, town spacing), deltiasgaming.com (Stillwater Prison).
- Grow a Garden: allthings.how (how to play for beginners: tutorial banner, Sam, first carrot badge), gag.gg.
- Fisch: destructoid.com (beginner guide: dashed path, Moosewood banner), allthings.how (reel tutorial), ours 12-08.
- 100 Days at Sea: progameguides.com / allthings.how beginner guides (bonfire first, radio marks survivors),
  allthings.how (islands), ours 12-08 + videos-2026-12-10.md.
- DOORS: rblxguide.com (Guiding Light: highlights keys/fuses, death tips).
- A Dusty Trip: progameguides.com (map guide, ending), sportskeeda.com (guide), ginx.tv (ending explained).
- Pressure: urbanshade.org (Documents), dungeonpath.com (documents guide), sportskeeda.com (Raveyard documents).
- Raft: raft.fandom.com (Islands, Story), techraptor.net (walkthroughs), trueachievements.com (Historian achievements).
- Lighting: create.roblox.com (Enhance outdoor environments tutorial; Atmosphere; Light sources), devforum.roblox.com
  ("Guide to lighting", "Tips on realistic lighting", "Improve lighting step by step", horror lighting threads).
- Compass UX: BetterHud compass docs (mintlify), Unreal Fab/forum compass marker system, Unity Compass Navigator Pro.
