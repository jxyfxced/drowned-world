# Study: sacks, death loot, monsters, sizes, day/night length (A-AI research agent, 2026-12-10)

Web research in our own words (wikis, guides, update notes). Fandom wikis refused automated reads (HTTP 402), so the
numbers come from guide sites; where sources disagree it says so. Builds on `study-99nights.md`,
`study-objectives-look-2026-12-10.md`, `hands-on-2026-12-09-99nights.md` (not repeated here). Our current values
are from `src/shared/Config.luau` on 2026-12-10.

## 1. Sacks / bags

### 99 Nights in the Forest
- **Sack tiers (slots = items, one log = one slot):** Old Sack **5** (everyone spawns with it), Good Sack **15**
  (chests, Pelt Trader trade 1), Infernal Sack **20** (volcano chests / Cultist King; cooks raw meat put in it),
  Giant Sack **25** (legendary/gold chests, Pelt Trader trade 3), Admin Sack 99,999 (update-party event only).
  Scavenger/Explorer class **+2** on every sack.
- **What goes in:** loose world things you could otherwise drag by hand: logs, scrap, coal, fuel cans, food,
  animal corpses (fuel), chests' loot, even a **downed teammate's body** (guides: carry a downed friend home in your
  sack and revive at camp). Flowers take no space. Guides mention one item that can't be bagged but don't name it;
  big fixed things (chests, structures, the kids) are not bagged (kids are walked home).
- **Controls:** aim the cursor at the thing and press **F** to store (mobile: a sack button). "Unstore" is also F:
  you **can't pick** which item comes out, it is **last in, first out**. Hotbar tools (rod, revolver) drop with
  Backspace; the sack and axe can't be dropped. You can also click-hold to drag a thing in the air and let go over
  the fire / shredder / pot.
- **Inventory vs sack:** there is a hotbar of tools/weapons/armour and the sack; there is no big general inventory.
  Materials live in the world (logs on the ground, fuel in the fire, scrap fed to the grinder), the sack only moves
  them. Tip widely given: "empty your sack straight into the shredder/fire".
- **Death:** sources conflict. Most guides: you go to a downed state (bandage/medkit revive by a friend; 45 R$
  self-revive button for ~12 s); if not revived you spectate and come back next day with most items; what you
  were carrying can be left at the death spot and must be fetched.

### Dead Rails
- Same family (99 Nights took the drag/sack idea from it): **click-hold (tap-hold) to drag** anything: coal, corpses,
  furniture, bonds. A **sack** holds dragged things (a +5 storage game pass exists); a small hotbar holds guns and
  tools. Dead zombies can be dragged or bagged, then **sold** or burned as fuel. Z welds a thing onto the train.
- **Downed/death:** when you go down, your **items scatter on the ground** around you; a friend revives with a
  bandage (Doctor class can trade half their HP). Guides warn that dragging near a body can fling the gear away.
  If nobody revives you, you are out for the run. 45 R$ self-revive (14 s window) per one guide.

### 100 Days at Sea (closest raft hit)
- Hotbar tools + a chest/storage UI on the raft; harpoon junk, carry it to the bonfire. Raid enemies go for your
  storage boxes. No public numbers for a sack.

### Recommendation for us (simple enough for an 8-year-old)
- **Bag (G panel, slots by kinds; 10 / 14 / 18 with packs, as now)** = small stackable stuff that never touches the
  world: planks, plastic, scrap, rope, fish, food, medkits, bait. Survives a full death.
- **Hands / Sack** = *big loose things* you see in the world: junk, gas cans, supply crates, tanker crates, fish too
  big to stack, a mimic body, **a downed crewmate**. One thing = one slot, whatever it is. Sack 5 slots now;
  later sack tiers 5 → 10 → 15 found in places (no shop lock). Out = last in, first out; one key / one button.
  Let go over the fire, shredder, pot, workbench = it goes in (we already do this).
- **Never in a sack:** a boss or living enemy, an awake player, placed raft pieces, chests, survivors (they walk).
- **On full death the sack and hands drop, the bag stays.** Easy to understand ("you drop what you were carrying").

## 2. Death loot

| Game | What happens to items | Timer | Who picks up |
|---|---|---|---|
| 99 Nights | Downed → revive; if not, most items kept, carried things can be left at the death spot | none stated | anyone |
| Dead Rails | Items **scatter** around the downed body | stays while the run lasts | anyone (friends drag it back) |
| 100 Days at Sea | Downed/revive; storage on the raft stays | none stated | — |
| Common survival games (Rust, Minecraft) | Drop at death spot | Minecraft 5 min, Rust bag ~5 min | anyone |

**Recommendation:** after our 30 s downed time ends (DOWNED.Seconds) the player wakes on the raft; their **sack +
hand item drop as one glowing "lost bag" with their name** at the spot (floats if in water, with a beam like
objectives). **Only their crew** can pick it up (no griefing, keeps co-op kind); it **disappears after 180 s** (one
daylight) or at the next dawn, whichever is first. The bag (stack inventory) is never lost.

## 3. Monsters and bosses in the hits

| Game | Creatures | What makes them memorable |
|---|---|---|
| 99 Nights | **The Deer** (antlered, man-tall, can't be killed, stunned by flashlight/fire, "hungry" frenzy), Owl (moves when you move), Ram (stops, charges, knocks trees), Bat (blind), Cat (red circle on the floor before its pounce); **wolves / alpha wolves / bears** (75 / 125 / 300 HP, 20 / 25 / 40 dmg) guarding kid caves; **cultists** (coloured jackets per type, crossbows, juggernaut, shadow, brute), raids every few nights with a red warning bar; **aliens** from a UFO event ("something mysterious is flying above you"), grey elites, mothership; Frog King (splits); Cultist King (summoned with gems) | One signature silhouette (the deer), a stun rule kids get (light beats it), warning text before raids, floor circle before a big hit |
| Dead Rails | ~10 zombie variants (banker, sheriff, miner that explodes), **werewolves** (full moon, red glowing eyes, 500 HP), **vampires** (blood moon, appear near you), outlaws on horses, **aliens** (raygun), skeletons, Ghost of Lincoln, minibosses (Heavyweight Zombie in a boxing ring 800 HP, Rockefeller 1,000, Goliath 3,000), **Nikola Tesla** 5,000 HP (lab, caused the outbreak) | Night *type* announced by the sky (clouds / full moon / red sky / green storm); bosses tied to a place and to the story |
| 100 Days at Sea | Night raids: ghost pirates (green see-through ships, night 1 always), Buku tribe, **aliens from a UFO** (weakest, drop a transponder that spawns an alien island), **Kraken** (tentacles ~500 HP each burst from the water, ~3,000 HP total, hit the base centre); bosses: Ancient Squid (tablets), Ghost Galleon, Captain Greenbeard, Lord of Lava + 3 fire golems, Yeti, Snorflord | Warning the day before a raid + at nightfall; sea monster attacks the raft itself |
| DOORS | Rush (lights flicker, roar, hide), Ambush, Seek (eyes on the walls, then a chase), **Figure** (blind, hunts by sound), Halt, Screech, Hide | Every entity has a **cue** (light flicker / sound / eyes) and **one counter** |
| Pressure (deep-sea lab) | **Angler** family (one light flicker + growing scream), Blitz (two flickers, silence, boom), Pandemonium (fast flicker, locker minigame), Searchlights (giant eye with light beams) | Deep-sea horror with lights as the telegraph; the angler-fish lure is the hook |
| Forsaken | Slasher, c00lkidd, John Doe (traps), 1x1x1x1, Noli (illusions) | Each killer one role + one look; chase music |
| A Dusty Trip | Mutants, cowboy mutants, bandits, Vampire (church), Pharaoh, Headless Horseman | Boss stands at a landmark you drive past |

**Archetypes that keep coming back:** aliens + UFO event (3 hits!), cultists/hooded people, big wolves/bears with
glowing eyes, zombies/mutated people, ghosts/ghost ships, a sea monster that attacks the base (kraken tentacles),
an unkillable stalker held off by light, deep-sea anglers. **What makes one stick:** one clear silhouette, glowing
eyes or a glowing part, a sound before you see it, a telegraph (floor circle, charge pause, flicker) and one simple
counter (light, hide, shoot the glow).

### Recommendation: 8 creatures for Sunny Bay (fit the Hollow / Deepwell story)
All "came up with the Hollow water" or "changed by it" (story.md rule). Mesh prompts follow art-style.md: bright,
chunky, stylized, all ages, no gore.

1. **Mimic crate (night, every night)** — telegraph: drifts *against* the current. Prompt: *"stylized wooden supply
   crate creature, lid opens like a mouth with rounded teeth, two glowing teal eyes in the gap, small crab legs,
   chunky cartoon, bright"*.
2. **Hollow crabs (swarm, raids)** — Prompt: *"chunky cartoon hermit crab using a traffic cone as a shell, glowing
   blue-green spots, big friendly-scary claws, bright stylized"*.
3. **Reef shark (day, water danger)** — fin first, circles, then a lunge with a splash ring. Prompt: *"stylized
   cartoon shark with barnacle patches and glowing teal gill lines, chunky low-poly-friendly shape, bright"*.
4. **Barnacle Crew / Soggies (changed people, cultist role)** — they worship the Hollow, carry lanterns, raid on
   raid nights. Prompt: *"cartoon beach-town person in a yellow raincoat with a crab-claw arm and barnacles on the
   shoulders, glowing teal eyes, hooded, chunky, kid-friendly"*.
5. **Anglerman (stalker, can't be killed, light scares it)** — our "deer": a lure light out in the dark pulls you
   from the fire circle. Prompt: *"tall thin deep-sea anglerfish creature standing on two legs, glowing lantern
   lure on its head, huge round eyes, wet dark blue skin with teal glow lines, stylized, spooky not gory"*.
6. **Drill-hole aliens / "Deepwell divers" event (UFO-style event at sea)** — glowing lights rise from the water
   at night ("Something is rising from the water"), small glowing deep-sea people with ray tools; drop a beacon that
   marks a sunk Deepwell lab. Prompt: *"small cartoon deep-sea alien with a round glass diving helmet, big black eyes,
   glowing jellyfish-like tendrils, holding a glowing tool, bright stylized"*.
7. **Gator King (Act I boss, Sunny Bay landmark)** — giant changed alligator on the flooded mini-golf/harbor;
   red-circle telegraph before its tail slam. Prompt: *"giant cartoon alligator boss covered in barnacles and
   seaweed, glowing teal eyes and belly spots, wearing a broken pier sign as armour, chunky stylized"*.
8. **The Kraken / The Mother (late boss + Act V)** — tentacles burst from the water around the raft (100 Days at
   Sea proved this works), the head comes up only at the end; weak spot = glowing sacs. Prompt: *"huge cartoon
   kraken octopus rising from the sea, purple with glowing teal suckers and spots, one giant golden eye, barnacled
   tentacles, bright stylized boss"*.

## 4. Sizes

| Source | Number |
|---|---|
| Roblox avatar | classic ~5 studs tall; humanoid/Rthro ~5.25–6.5 studs (Creator Hub) |
| Doors (DevForum builders) | 5 wide x 8 tall works; 5 x 10 "to be safe" for tall avatars |
| Raft (Redbeet, PC) | foundation **1.5 m** (dev reply, 2020); start raft 2x2 = 3 x 3 m. Player ~1.8 m, so a tile is ~0.8 of a player = ~4 studs in Roblox terms |
| Build a Boat for Treasure | small cube blocks on a fine grid (wiki: "usually 1x1x1" block units) |
| 99 Nights campfire | no stud number published; safe circle grows each campfire level; ours is 26 studs + 3/level |
| Ours (Config) | `RAFT_CELL_SIZE = 12` (raised by brother A: "pieces were far too small"), thickness 1, max radius 5 cells (60 studs), hut posts 6.5 studs |

**Recommendation:** keep the floor tile at **12 studs** (2.4 players; a crew of 4 stands on one tile, phones can
tap it, few parts). Realistic Raft scale (4 studs) would mean 9x more pieces, too fiddly for kids. Walls: **10 studs**
high (2 players; fits a **5 x 8** doorway with a lintel), half-wall/railing 3 studs. Hut posts 6.5 are fine for an
open straw roof but too low for a door wall.

## 5. Day / night length (real time)

| Game | Day | Night | Full cycle |
|---|---|---|---|
| 99 Nights | ~3 min | ~1.5 min (first nights feel shorter) | ~4.5 min |
| 100 Days at Sea | 3 min | 1.5 min (starts after the bonfire hits 100%) | 4.5 min |
| Dead Rails | ~5 min (6 AM–9 PM) | ~2.5–5 min (sources differ; wiki: 1 in-game hour ≈ 20 s, night ≈ 3 min) | ~8 min |
| Fisch | 12.5 min | 12.5 min | 25 min |
| Grow a Garden | no night; weather events 2–5 min each, random | | |
| **Ours** | `DAY_SECONDS = 180` | `NIGHT_SECONDS = 60` | 4 min |

**Recommendation:** **day 180 s, night 90 s** (copy the two closest hits). 60 s is too short for mimics to swim in,
circle the fire and give a fight, and nights are our most exciting part. Optional: night 1 = 60 s (gentle start,
99 Nights' first night is short and quiet), raid nights 120 s.

## Sources
- rblxguide.com/games/99-nights-in-the-forest/items/sacks · bloxguidesgg.com/games/99-nights-in-the-forest/items ·
  theprofanedgeek.com (99 Nights dropping/unstore, F key, LIFO) · bloxinformer.com 99 Nights equipment ·
  rosenberryrooms.com + ofzenandcomputing.com (99 Nights revive, body in sack) · 99nights.net FAQ (death)
- pockettactics.com/99-nights-in-the-forest-monsters · driffle.com, deltiasgaming.com (99 Nights entities)
- bloxodes.com/wiki/dead-rails (+ /entities) · itemlevel.net Dead Rails beginner guide · slythergames.com + beebom.com
  (Dead Rails downed/revive, items scatter) · beebom.com/all-dead-rails-night-events · deadrails.wiki/wiki/Nights ·
  roblox.fandom.com RCM_Games/Dead_Rails · gamezebo.com Dead Rails Nikola Tesla
- allthings.how 100 Days at Sea (night raids; islands/bosses) · bloxodes.com/wiki/100-days-at-sea/bosses ·
  100daysatsea-wiki.pages.dev (cycle 3 + 1.5 min)
- dotesports.com + progameguides.com (Pressure monsters) · destructoid.com, games.gg (DOORS entities) ·
  destructoid.com, bluestacks.com (Forsaken killers) · progameguides.com (A Dusty Trip enemies/bosses)
- steamcommunity.com/app/648800 (Raft dev: foundation 1.5 m) · raft.fandom.com (2x2 start) ·
  create.roblox.com avatar specifications · devforum.roblox.com "What should be the ideal door size?" ·
  build-a-boat-for-treasure.fandom.com/wiki/Material
- pockettactics.com/fisch-seasons (Fisch 25 min) · progameguides.com Grow a Garden 2 weather (2–5 min events)
