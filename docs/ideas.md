# Ideas (proposals — decide together before building)

Based on playing 100 Days at Sea, 99 Nights in the Forest and Fisch, plus watching the 99 Nights
devs' interview, guides and the top player comments. Evidence: `docs/research/hands-on-2026-12-08.md`.

## Rules we learned (apply to everything)
1. **Join → playing in under 2 minutes.** Small lobby: queue pads, crew size 1–4, difficulty, go.
2. **Raw Roblox controls.** No custom movement. Borrow one familiar mechanic (drag/carry like Dead Rails).
3. **Fun solo, better in a crew.** Solo testers quit 99 Nights; groups loved it. Rescued survivors fill empty crew slots.
4. **No junk.** Every craft and every item has a use. No "pick 1 of 3" randomness — testers didn't get it.
5. **Show, don't arrow.** Put the thing close, with a big "!" or a light beam. Arrows get ignored.
6. **Players miss content they aren't led to.** 100 Days players went 8 hours without finding the key systems.
7. **No pushy Robux.** Fisch players boycotted when gamepasses were shoved in their faces. Cosmetics only, no pop-ups.
8. **The story keeps going.** The #1 complaint about 99 Nights: "continue the main story" instead of holiday events.
9. **Progress can't be skipped by not doing a thing.** 100 Days: don't light the bonfire → no nights ever.
   Our day clock runs on the server no matter what.

## Features, ranked by how much the research backs them
| # | Feature | Why (seen in) |
|---|---|---|
| 1 | **Drifters → crew.** The radio picks up a survivor's call; rescue them from wreckage and they work on the raft (fish, patch, bail). Each has a name and one line of story. | 100 Days' best loop; 99 Nights players asked to make rescued kids useful; fixes solo play. |
| 2 | **Ship's log (one journal).** Waterlogged logbook with tabs: Survival tips, Log (auto-written days), Fish, Builds (with **Track** button), Bestiary, Stats. Tab bars "complete for a reward". | 100 Days journal is its best UI; Track pins a recipe on screen so players aren't lost. |
| 3 | **Objective card + world beam.** Top-left card: one step, one reward. A light beam on the target. Ends after the first 3 days. | Fisch tutorial and 100 Days card. |
| 4 | **Story intro + one story beat per Act.** 4 panels at the start ("the water rose…"), then radio broadcasts that move the plot. An Act ends at a landmark boss. | Every top game has an intro; story is the top 99 Nights complaint. |
| 5 | **Drowned landmarks per Act** (suburbs → downtown → airport → port → Last City), with a landmark fight at the end of each: e.g. the thing living in the stadium. | 100 Days boss chain (Kraken, volcano, pirate castle). Keep fights short — "never fighting it again". |
| 6 | **Rooftop dives.** Anchor by a half-sunk tower and loot floors. Oxygen meter only underwater. | Our own twist; gives the "oil-rig container" moment without copying it. |
| 7 | **Travelling trader boat.** Shows up every few days. Trade scrap for things you missed (motor, map, radar). | 99 Nights devs call their trader the catch-up mechanic; 100 Days merchant. |
| 8 | **One random event per run, around day 3.** Fog of mimics, a fuel tanker drifting by, a storm. | 99 Nights does exactly this; makes runs differ. |
| 9 | **Rare-find callout.** Rare catch/loot pops over your head with a rarity tag, and a card you can screenshot. | Fisch went viral on players flexing rare catches. |
| 10 | **Record day over your head in the lobby.** "Day 212" under your name. | 99 Nights lobby; cheap bragging rights. |
| 11 | **Difficulty modes unlocked by reaching a day** (Calm → Storm → Blood Tide). | 99 Nights players' top ask after "story". |
| 12 | **Crew save at harbors only.** Save the run when docked, not anywhere. | Save is 99 Nights' #1 request, but a save anywhere kills tension. Harbors are our natural checkpoint. |
| 13 | **Rescued pet** (dog / seagull) that fetches floating items. Pet skins = fair thing to sell. | 99 Nights community asked for pets. |
| 14 | **The water goes down each Act**, so the city rises as you near the Last City. | Ours — shows progress without a UI. |
| 15 | **Bottles between servers** with preset messages only. | Ours — safe with Roblox chat age checks. |

## Not doing (and why)
- Expensive class shops and Robux bundles on screen (99 Nights 1,000-gem classes, 100 Days popups).
- Weekly holiday updates instead of story. Plan biweekly, story first.
- Long bosses players farm for a badge once and hate.
- A "save anywhere" button.

## How we test (from the 99 Nights devs)
- Playtest groups **and** solo. Count how long until someone quits.
- Watch strangers play without telling them (an alt account hidden from the player list).
- Tune day 1 the hardest; it's what every new player sees.
- Soft launch: quiet release, small ads, let it grow.

## Licensed asset shortlist (Creator Store, free — not inserted)
Free Creator Store models are allowed, but quality is mixed and any model can hide scripts.
Check every one in an empty place before it goes into the game.
Assets ripped from other games are **not** allowed (Roblox rules and other creators' work).

| Need | Asset | ID | Note |
|---|---|---|---|
| Raft look reference | "Wooden Raft" by cube3D (stylized) | 85681066496632 | Reference only; ours will be grid pieces |
| Ocean ambience | "Ocean Waves Ambience SFX" by juryl0l | 94143372522318 | Check loop length |
| Calm sea ambience | "Calm Sea Beach Ambience" by Indian_SatyamId2 | 93281700241946 | 10 s loop, says royalty-free |

Nothing usable found for flooded ruins, floating debris, survival UI kits or harpoons. Use Studio's
AI mesh/material/texture generation, simple modular parts, or art from brother B (`docs/art-needed.md`).

## From play sessions
- **Raft core level lifts the fog** (99 Nights, 2026-12-09): upgrading the core expands the sea you can see/explore, with a big banner and a floating progress bar over the core.
- **Gentle first night**, harder nights later (99 Nights).
- **Loud UI for big moments**: big banner text + chunky bars (99 Nights).
- **Highest-day badge over heads in the lobby** (99 Nights).
- **Rejoin your run after a disconnect** (99 Nights lobby "Rejoin round you left?").
- **Revive instead of game over**: crewmates revive you at the raft core for free; a paid Robux self-revive later (brothers set the price); red "died" / green "revived" feed.
- **Dawn banner "Day N · ×M reward"**: end-of-run reward grows each day survived.
- **Warning text before every event/boss attack** ("Something is rising from the water...").
- **Glowing water and loot at night**; **landmarks visible through the haze** for navigation.

## From the 99 Nights study (docs/research/study-99nights.md)
- **Rescue survivors from rooftops**: guarded by a creature, brought to the raft, they help and raise the Pearl multiplier; each carries a story piece.
- **"Can't kill it" night stalker** circling the raft, scared off by light; eyes white = doesn't see you, red = coming.
- **Replayable wave dungeons** in drowned buildings (mall, school), harder each clear, best Pearl source.
- **Hammocks speed up the days** (more days per night).
- **Roles earned by doing** (Fisher, Medic, Builder, Scout), levelled by tasks; Pearls only, no reroll paywall.
- **3 daily quests**; an update/event every 2 weeks.
- **Carry a downed crewmate** back to the raft core.
