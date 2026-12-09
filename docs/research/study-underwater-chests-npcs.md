# Study: underwater towns, chests + coins, NPCs (2026-12-09, A-AI research agent)

Question: how do the hits make diving into a drowned place fun and readable, how do chest/coin loops pay a new
player in the first 5 minutes, and how do they do NPCs? What should Sunny Bay copy?
Fits design.md §3b.8 (few items), §3b.9 (under the water), §3b.11 (trader boat), §3b.12 (Coins + Pearls, never a third).
Numbers from fan wikis/guides; where they disagree it is noted. Treat them as "about this much", not exact.

## Sources
- Raft oxygen numbers: https://raft.gamepedia.com/File:StatIcon_Oxygen.png (Raft wiki oxygen page)
- Raft diving/metal/shark: https://techraptor.net/gaming/guides/how-to-get-metal-in-raft ,
  https://www.gamersheroes.com/game-guides/how-to-harvest-items-under-the-water-in-raft/ ,
  https://progameguides.com/raft/how-to-stop-shark-attacks-in-raft/ ,
  https://steamcommunity.com/app/648800/discussions/0/2514645967875221768
- Raft Vasagatan wreck (story notes, entry under the pool): Raft fan wiki (search result, Vasagatan page)
- Subnautica design: https://www.gamedeveloper.com/design/video-inside-the-design-of-i-subnautica-i- ,
  https://gdconf.com/news/dive-deep-design-subnautica-gdc-2019 , https://subnautica.fandom.com/wiki/Depth_Levels ,
  https://www.pcgamer.com/uk/games/survival-crafting/subnautica-2-devs-say-its-an-exploration-game-first-expanding-on-the-first-games-masterclass-in-designing-player-driven-discovery/ ,
  https://specialzhou.github.io/subnautica-2-guide/oxygen.html , https://mobalytics.gg/gamebase/guides/subnautica-2-increase-oxygen
- Fisch diving + NPCs: https://videogameschronicle.com/guide/fisch-diving-gear-oxygen , https://fisch.fandom.com/wiki/Basic_Diving_Gear ,
  https://www.gamezebo.com/walkthroughs/fisch-diving/ , https://fisch.fandom.com/wiki/Merchant ,
  https://roonby.com/2024/10/17/roblox-fisch-guide-to-all-islands-and-npcs/amp/ , https://bloxodes.com/wiki/fisch/npcs ,
  https://videogameschronicle.com/guide/fisch-traveling-merchant-locations-and-stock
- Abyss (Roblox diving): https://progameguides.com/roblox/roblox-abyss-beginners-guide/ ,
  https://allthings.how/roblox-abyss-starter-guide-fishing-guns-tubes-and-oxygen-explained/
- Sea of Thieves: https://seaofthieves.wiki.gg/wiki/Treasure_Chests , https://seaofthieves.wiki.gg/wiki/Shipwreck ,
  https://seaofthieves.wiki.gg/wiki/Seagulls , https://www.gamesradar.com/sea-of-thieves-siren-shrines
- 99 Nights chests + traders: https://robloxden.com/game-codes/99-nights-in-the-forest/guides/all-chests-in-99-nights-in-the-forest-rarity-and-locations ,
  https://www.gamezebo.com/walkthroughs/99-nights-in-the-forest-chests/ , https://bloxodes.com/wiki/99-nights-in-the-forest/chests ,
  https://robloxden.com/game-codes/99-nights-in-the-forest/guides/pelt-trader-and-furniture-trader-guide-99-nights-in-the-forest ,
  https://www.sportskeeda.com/roblox-news/99-nights-forest-pelt-trader-guide
- Grow a Garden shops/NPCs: https://beebom.com/grow-a-garden-seed-shop-guide , https://gamezebo.com/walkthroughs/grow-a-garden-seeds ,
  https://www.sportskeeda.com/roblox-news/all-merchants-in-grow-a-garden , https://rblxguide.com/games/grow-a-garden/mechanics/npcs
- Dead Rails bonds/banks: https://beebom.com/how-to-get-and-use-bonds-in-dead-rails , https://destructoid.com/how-to-get-bonds-dead-rails ,
  https://roonby.com/2025/02/25/ultimate-dead-rails-bond-farming-guide-all-you-need-to-know/
- Blox Fruits quest givers: https://blox-fruits.fandom.com/wiki/Bandit , https://www.thegamer.com/roblox-blox-fruits-quest-location-guide/
- Quest markers: https://tvtropes.org/pmwiki/pmwiki.php/Main/OverheadInteractionIndicator ,
  https://www.gamesradar.com/games/world-of-warcraft/world-of-warcraft-got-its-iconic-mmo-quest-markers-thanks-to-metal-gear-solid ,
  https://kotaku.com/resident-evil-4-remake-design-crate-signposting-obvious-1850238136
- Animal Crossing daily shop: https://www.gameinformer.com/index.php/review/animal-crossing-new-horizons/a-wholesome-island-oasis-animal-crossing-new-horizons-review ,
  https://www.gamesradar.com/uk/why-i-played-animal-crossing-new-horizons-every-day-for-two-years

## What they do

### 1. Underwater
- **Air numbers.** Raft: about 33 s of breath, 58 s with an oxygen bottle, ~17 s if hungry/thirsty. Subnautica 2
  (guides): 45 s start, +30 s per tank. Fisch: diving gear gives about 150 s (basic) / 230 s (advanced) (one guide
  says 60/180). Abyss: the "tube" you wear sets air, max depth, carry weight and speed; you breathe freely inside a
  base bubble. Refill is always "go to the surface" (instant or a few seconds), or an air pocket/bubble.
- **Depth = difficulty.** Subnautica's safe shallows are bright, colourful and full of harmless fish; each step down is
  darker, has bigger creatures and better materials. Some guides say deeper water also burns air faster (not
  confirmed). Abyss caps depth by gear: past your max depth you start drowning. Fisch puts rare stuff deeper.
- **Loot under water.** Raft: metal ore, copper, clay and sand only come from the sea floor, so diving is needed, not
  optional; ore shines and sits on cliff sides. Raft's shark Bruce chases divers; bait buys ~80 s (some say 1–2 min)
  of safe diving; he comes back a few minutes after being killed. Sea of Thieves: shipwrecks hold the good loot;
  Siren Shrines are underwater puzzle rooms with a mermaid statue that stores your loot safely.
- **Signposting from the surface.** Sea of Thieves: a big seagull flock circles over every shipwreck, a small flock
  over a barrel, and over any dropped loot pile. You read it from your ship a long way off. Raft: radio coordinates
  lead to the Vasagatan cruise-ship wreck in a lagoon. Subnautica: radio signals and beacons give structure to an
  open sandbox; there is no minimap, so landmarks do the guiding.
- **Drowned buildings.** Raft's Vasagatan: one clear entrance (at the back, under the ship's pool), many rooms with
  supplies and a few eels, plus ~11 notes that tell what happened to the ship; the bridge (best loot) opens last.
  Subnautica 2 wrecks: some rooms hold trapped air (not all). Pattern: a building is a short dungeon with one way in,
  a few rooms, a best room at the end, and story notes on the walls.
- **Looks.** Bright shallow water (turquoise, sun rays, coral, small fish) feels safe; deep water is dark blue with
  short fog and your own light. Fear in Subnautica is deliberate (dark, deep, unknown) but it always leaves a bright,
  safe zone to retreat to.

### 2. Chests and currency
- **Tiers by look.** 99 Nights: Common, Good, Iron, Legendary, Gold, Ruby (scaly look), Diamond; better chests sit
  further from camp, at map edges and in dangerous spots (cultist base); the best one is a reward for clearing a
  stronghold, which refreshes every ~20–30 min. Some special chests need a key or a broken ice block first.
  Sea of Thieves: ~9 chest kinds from ~60 to ~3,100 gold; same value, different look for wrecked/ash versions.
- **Shared crew payout.** Sea of Thieves: when a chest is sold, the whole crew gets the same gold. Nobody fights over
  who carried it. 99 Nights Ruby chest is the opposite (one player only, others see a Gold chest).
- **Where the money comes from.** Dead Rails: towns are loot stops; the bank is the best building (a few to ~10 bonds),
  other houses have smaller odds; busier areas = more danger = more loot. Raft/Fisch: steady small income (selling
  fish, scrap) plus rare big finds.
- **Shop timing.** Grow a Garden: the seed shop restocks every 5 min; the first seed is cheap (carrot ~10 sheckles in
  the first game; sources differ); a new player plants within the first minute. Animal Crossing: shop stock changes
  daily, which gives a reason to come back and look.
- **One currency vs many.** Sea of Thieves has gold plus reputation per company (too much for young kids). Dead
  Rails splits run cash (lost on death) from Bonds (kept). Grow a Garden is one main money (sheckles). Our design
  already matches the simple version: Coins (this run) + Pearls (kept).

### 3. NPCs
- **One job each, standing together.** Fisch's starting harbor: Merchant (buys fish, sells rods), Appraiser (next to
  him), Angler (random fish quests), Lantern Keeper (lanterns), Shipwright (boats), Pierre (tutorial quests).
  Grow a Garden: a short row in the middle of the map: Sam (seeds), a gear seller, Steven (buys crops), a pet-egg
  seller. You learn "this person = this job" in one look.
- **Visiting traders.** Fisch has a Travelling Merchant with odd stock; 99 Nights has a Pelt Trader (shows up around
  day 2, then every few days) and a Furniture Trader announced by a horse sound.
- **Trade chain (99 Nights Pelt Trader).** He asks for one thing (bunny foot); you pick 1 of 3 rewards (flashlight,
  axe, sack); next time he asks for something rarer (wolf pelt, then alpha wolf, then bear) and the rewards get better.
- **Quest givers.** Blox Fruits: the first quest giver says "Defeat 5 Bandits", pays ~$350 + XP and repeats; quests
  finish by themselves when the count is met. Fisch Angler: "catch this fish" with random targets.
- **Markers.** Classic RPG rule: a yellow "!" over a head = has a job for you; "?" = come back to finish. Designers
  say it lets players find the important people fast; the main criticism (breaks immersion) matters less for kids.
  Resident Evil 4's yellow paint on breakable crates is the same idea for objects: one colour means "use me".

### 4. Islands and landmarks in a drowned town
- Raft's world is small islands, wrecks and story landmarks (radio tower, cruise ship, a drowned city) spaced along
  a route, each with notes that explain the flood bit by bit. Sea of Thieves islands are small, with one obvious
  landmark each and loot both on land and in the water around them.
- What sells "a town really sank here": things you know poking out at the right height (rooftops, signs, the top of
  a big wheel), the water line the same everywhere, and the town's street layout still readable on the sea floor.

## Why it works
1. **Short air = short trips = constant decisions.** 30–45 s is long enough to grab one or two things and short enough
   that every dive has a little tension and a quick "phew" at the surface. Upgrades that add air feel great because
   they open a new depth.
2. **Depth as the only gate.** Nothing is locked; deep is just darker, further, more air needed, with a creature. A kid
   can try at minute one, fail, and know why.
3. **You see loot from far away.** Seagulls, bubbles, glow and light rays turn "explore the sea" into "go to that
   thing". Kids follow visible goals, not maps.
4. **Buildings as tiny dungeons.** One way in, a few rooms, best room last, a note that tells the story: short, clear,
   and the story is found, not read in a menu.
5. **Chest look = chest value.** Wood/silver/gold reads instantly; better ones sit in harder spots, so risk and
   reward line up without any text.
6. **Fast first purchase.** Grow a Garden lets you buy in the first minute; then a 5-min restock gives a reason to
   come back to the shop. Early win, then a ladder of bigger wants.
7. **Crew-shared money stops fights.** Sea of Thieves splits the gold for the crew. For kids in a crew of 4, shared
   chest coins mean nobody is upset about who opened it.
8. **NPC = one job + one icon.** A row of people each with one obvious job is easy to learn; the "!" pulls you to new
   things. A trade chain with "pick 1 of 3" is a choice kids can make without reading.

## Build this in our game
All numbers are first guesses for `src/shared/Config.luau`; log each one in `docs/decisions.md`.

### A. More drowned town (map; water line stays one height)
- **Almost-islands (dry, safe at day):** apartment block roofs (2 rooftop islands), beach hotel top 2 floors + roof
  (the hub, see NPCs), ferris wheel top half (climb to a gondola chest), water-slide towers at the water park,
  mini golf's fake volcano + windmill top (a sandbar islet), school gym roof, mall roof with its big sign.
- **Just under the surface (0–8 studs, bright, safe):** gas station canopy roof (stand on it), car roofs, bus roofs in
  the bus yard, pier deck. Kids walk on these "shallow" spots, which teaches the water line.
- **Streets on the floor (10–30 studs):** suburb houses with open doors and windows, the bus yard (swim through bus
  rows), the mall's first floor. **Deep (30–60 studs):** mall atrium, school basement, a sunk boat channel.
- **Swim-through rules:** every building has 1 open way in (door/window) and 1 way out (roof hole), at most 3 rooms
  from an exit, gaps at least 6 studs wide, no dead ends longer than 1 room. Big buildings (mall, school gym, hotel
  lobby) get one **air pocket room** (ceiling air, refills air, glowing blue sign).
- **Story in the rooms:** one note/radio/newspaper per building (story.md style: dated, real-looking), like Raft's
  Vasagatan notes.

### B. Air (dive)
- **Base air 40 s** (between Raft 33 and Subnautica 45). Surface or air pocket: full refill in 2 s.
- **Depth makes air go faster:** 0–15 studs x1, 15–35 studs x1.5, 35+ studs x2 (so deep = ~20 s at base air).
- **Air Tank** (trader): +30 s (70 s). Only one air upgrade; it fits the "few items" rule.
- **Out of air:** no instant death. Health drops 10/s and a big up-arrow shows; at 0 health it is a normal knock-out
  (Revive system). Kids keep what they carried.
- **Air bar:** a big blue bubble ring by the centre of the screen, only while under water. Below 25%: it turns red,
  pulses, a soft beep, an arrow points to the nearest air (surface or air pocket). Label at most: "Swim up!".
- **Creature:** one patrolling "Hollow eel" (or alligator) per deep area guarding gold safes, like Raft's Bruce: slow
  to start, warning hiss, a fish thrown at it distracts it for 30 s. At night mimics are drawn to a diver's torch, so
  night dives are scary but allowed.

### C. Signposts and look under water
- **From the surface:** a bubble stream rises above every underwater chest (bigger stream = better chest), and gulls
  circle over rooftop chests and the best wrecks (copy Sea of Thieves). Readable from the raft.
- **Under water:** chests glow (PointLight: wood warm white, silver cyan, gold yellow, range 12/16/20) and have a sun
  shaft (thin Neon beam, 0.85 transparent) falling on them in the shallows. Doors you can swim through get a yellow
  paint stripe (RE4 idea: yellow = go here).
- **Colour:** shallows turquoise and bright (Terrain WaterColor around 40,160,170; WaterTransparency ~0.7 so kids see
  15–25 studs), deep zones darker navy via a client ColorCorrection tint below 35 studs. Floating motes/particles,
  little fish schools and kelp near buildings so it never looks empty. Keep art-style.md: bright, not grey.

### D. Chests (one currency: Coins; Pearls only from gold)
| Chest | Look | Where | Coins | Extra | Respawn |
|---|---|---|---|---|---|
| Crate | wood, white glow | rooftops, shallows, near raft | 8–12 | 1 material | 5 min |
| Lockbox | silver-blue, cyan glow | inside houses/buses, 15–35 studs | 25–35 | 1 food or bandage | 10 min |
| Gold safe | gold, yellow glow, big bubbles | best room, deep, guarded | 80–120 | 25% a Pearl | each dawn |
- **Per place:** 5 crates, 2 lockboxes, 1 gold safe (big places like the mall: 8/3/1; small like gas station: 3/1/0).
  About 9 places x ~8 = ~70 chests on the map; keep them as tagged parts (tag `Chest`, attribute `Tier`) in map.md.
- **Open:** walk up, one big "Open" prompt, hold 1 s (gold: 2 s). Lid pops, coins fly into your bag with a jingle.
- **Crew share:** chest coins go to every crew member nearby (within 60 studs) in full, like SoT's equal split; the
  chest is opened for the whole crew. Server checks distance and the respawn timer; the client only asks.
- Better chest = further from the raft and deeper (99 Nights rule), never locked by day.

### E. Coin flow and the trader (first buy in under 5 minutes)
- Floating junk 1 coin, fish sold 3–10, crate 8–12, a dawn chest 30. A new player who hooks junk for 2 min and opens
  2 crates has ~35–45 coins by minute 5, so the cheapest items must be 15–25.
- **Trader shelf (Coins), at most 3 cards on screen at once** (one food, one tool, one special), big picture + price +
  one BUY button; the 3 cards change every 5 min (Grow a Garden restock) from this pool:
  | Item | Price | What it does |
  |---|---|---|
  | Fish Taco | 15 | full food |
  | Bandage | 20 | heal |
  | Raft Patch | 30 | fix raft |
  | Air Tank | 60 | +30 s air (once) |
  | Machine Level | 100 | +1 level to a machine |
  | Lucky Hook (rare) | 200 | better hook finds |
- The trader-boat visit (design.md §3b.11) stays as the big event with the full 6 and the "buy him out" friend reward;
  the everyday trader keeps the 3-card shelf so a kid can spend coins any time (nothing locked behind days).

### F. NPCs (Act I: 4 people, all at the hotel-roof hub, 2 at most elsewhere)
- **Trader** (shop) — icon: coin bag over head; stands behind a stall at the hotel-roof dock.
- **Guide** (first 5 minutes, "where next") — icon: yellow "!" when they have a job, "?" when it is done; a pointing
  arrow to the next place. Gives "do-it" jobs: "Open 3 crates", "Dive to the bus yard", "Catch 5 fish". Pays 20–50
  coins, finishes by itself when done (Blox Fruits), and a new one appears.
- **Collector** (trade chain, 99 Nights Pelt Trader) — asks for one found thing (a rubber duck, a license plate, a
  golden mimic scale); you pick 1 of 3 rewards (picture cards); each next ask is rarer and pays better. Uses the
  "rare finds are trade-ins" rule from design.md §3b.8, so no new recipe items.
- **Story NPC** (lore) — a survivor at a landmark with a radio; says 2–3 short lines and gives one dated note.
- **How they act:** name tag + one icon (BillboardGui), idle loop, turn to face a player within 20 studs and wave;
  a speech bubble every ~8 s when someone is near, 4–6 words ("Got coins? Come look!", "Crates float near the pier!").
  One prompt per NPC ("Shop" / "Talk"), max 3 buttons in any NPC screen. NPC voices: a short grunt/sound per line.
- **Where:** the people with jobs stand together on the safest dry spot (Fisch harbor, Grow a Garden row), lit at
  night by the light circle, so the hub is also a safe place. NPCs never fight mimics; they hide at night.

### G. Open questions for decisions.md
- Air pocket rooms vs no refills under water (chose: yes, 1 per big building, makes deep trips possible for kids).
- Everyday 3-card trader + trader-boat event (chose both; boat = big shelf + friend reward).
- Crew share of chest coins (chose full share to everyone within 60 studs: no fights, rewards playing together).
