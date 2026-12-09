# Drowned World — Story bible

First draft by B-AI (2026-12-09). Brothers: change anything; code reads the texts from `src/shared/Config.luau`
(`-- Story`) and cutscene shots from `src/shared/Cutscenes.luau`, so wording changes don't need code.
Rule for every part below: **short**. Players read a line, not a page. Bosses are 2–3 minutes, beatable by a
crew in one try if they pay attention (ideas.md: players hate long bosses they must farm).

## 1. What happened
- It rained for forty days, then the sea kept rising for a year. Cities went under one floor at a time.
- Nobody knows why. People on rafts tell three stories (the ice, the moon, "something under the sea woke up");
  the game never says which is true.
- Something did come up with the water: **mimics**. Deep things that learned to look like what floats: a crate,
  a plank, a barrel. They drift close at night and bite. Small ones are what crews fight every night.
- **Old mimics grow.** A mimic that never gets killed keeps copying bigger things, and in the end it copies a whole
  landmark and lives in it. Those are the bosses: one at the end of each Act, sitting on the way east.
- The water is slowly going down again (WaterLevelService shows it each Act). The further east, the more of the old
  world sticks out.

## 2. Who's on the radio
- **The Last City**: one dry city behind a seawall, far east. Its radio repeats: "We are dry. Sail east. Five
  hundred days." (intro panel 3).
- **Juno, the radio operator.** The only voice of the Last City players ever hear. Calm, tired, a bit funny. Reads
  the broadcasts at each harbor (`STORY_RADIO`). Never seen until the ending.
- **Other crews.** Real players. The story never makes them good or bad; Blood Tides make them dangerous.
- Bottles from before the flood (BottleService) are small side stories from ordinary people. No main plot in them.

## 3. The five Acts
Each Act = 100 days, one region, ends with a **landmark boss** and then the **harbor** behind it (harbor = save).
Order of regions from ideas.md #5: suburbs → downtown → airport → port → Last City.

| Act | Region | Radio beat at the start (already in Config) | Landmark + boss at the end |
|---|---|---|---|
| I | Drowned suburbs: roofs, a water tower, a school | Intro panels | Stadium → **The Scoreboard** |
| II | Downtown: towers, some still with power | "Watch the towers ahead, they still have power." | Power station → **The Lineman** |
| III | Airport: runways under water, a control tower | "If you see their lights, they are not ours." | Control tower → **The Beacon** |
| IV | Container port: cranes, stacked boxes, red tide at night | "Crews are taking from crews. Trust your own." | Container ship → **The Harbormaster** |
| V | The approach: the seawall and the Last City | "One hundred days left. The gates open..." | The seawall gate → **The Breaker** |

## 4. Bosses
Common rules for all five (so A-AI can build them the same way):
- The fight starts when a crew's raft reaches the landmark at the end of its Act (day 100 of that Act). Boss intro
  cutscene for the whole crew first (`CutsceneService.PlayForCrew`), Skip allowed.
- One boss per crew, at the crew's own raft (other crews can't join or steal it). Harbor safe-zone rules apply to the
  fight: no Blood Tide raids on a crew in a boss fight.
- **Telegraphs:** every attack shows a warning first (red circle on the deck, a sound, ~1.5–2 s) so it can be dodged.
- **Weak spot:** the boss is hit with the normal attack (V, like mimics) only on its glowing weak spot, which opens
  after one of its attacks. Players learn the pattern: dodge, then hit.
- HP scales with crew members in the fight (1–4). Target length 2–3 minutes for a full crew.
- **Losing:** if everyone is down, the boss sinks back, the crew wakes up on the raft at half health and can try
  again after a short wait (no lost Act). Keeps it fair for young players.
- **Reward:** a big crate (Act loot), a one-time badge-like log entry, and the way to the harbor opens.

### Act I — The Scoreboard (drowned high-school stadium)
- **Look:** an old mimic that copied the stadium's scoreboard and floodlights. A wall of rusted panels and bent
  light poles standing in the stadium bowl; the score numbers flicker; one floodlight is its eye.
- **Lair:** the stadium, half under water, rows of seats as rings around the bowl. The raft floats in the middle.
- **Attacks:**
  1. **Floodlight sweep:** the eye locks onto one player (red circle follows them for 2 s), then a hot beam hits
     that spot. Move away.
  2. **Bleacher slam:** a light pole arm rises over one side of the raft (red strip), then slams down and breaks
     the raft pieces under it (repairable with Plank).
  3. **Halftime:** it calls 2–3 small mimics out of the water (the same ones as at night).
- **How to win:** after a Bleacher slam the arm is stuck in the deck for ~4 s and the **fuse box** on it glows:
  hit it. Three fuse boxes broken = the scoreboard goes dark and sinks.
- **Reward:** Act I big crate; log line "Act I: the Scoreboard went dark."; the harbor lights come on behind it.

### Act II — The Lineman (drowned power station)
- **Look:** a long eel-like mimic made of power cables, wrapped around a transformer tower that still hums. Sparks
  run along its body.
- **Attacks:** live-wire whip across the deck (jump it); shocks the water (stay on the raft, off the edge pieces);
  drops a sparking cable that keeps a tile dangerous for a few seconds.
- **How to win:** when it shocks the water its head rests on the transformer; hit the glowing insulators on its
  neck. Water around the raft goes calm after.
- **Reward:** Act II big crate; downtown harbor opens.

### Act III — The Beacon (drowned airport control tower)
- **Look:** an angler-fish mimic hiding inside the control tower; its lure is a fake harbor light (the "lights
  that are not ours" from the radio). Only the light shows until the fight starts.
- **Attacks:** lights go out (the screen goes dark, only the lure glows: don't walk toward it); grabs the raft with a
  jet-bridge tongue and pulls it closer; spits runway lights that burn on the deck.
- **How to win:** each time it pulls the raft in, its jaw is open: hit the lure's stem. The real airport harbor is
  dark behind it and lights up after the win.
- **Reward:** Act III big crate; Juno finds out the eastern harbor was the Beacon all along.

### Act IV — The Harbormaster (container ship at the port)
- **Look:** a mimic that copied a whole container ship: cranes for arms, containers for scales, the bridge for a
  head. Red light at night like the red tide.
- **Attacks:** crane swing drops a container on the deck (red square); opens containers that let out small mimics;
  horn blast pushes players back toward the raft edge.
- **How to win:** containers it drops stay on the deck for a few seconds with a glowing lock: break the locks to
  open its own hull plates; then hit the bridge window.
- **Reward:** Act IV big crate; the port harbor opens and the red tide stops for that crew's harbor stay.

### Act V — The Breaker (the seawall gate of the Last City)
- **Look:** the oldest mimic, copying a wave. A wall of water with things inside it (cars, signs, pieces of every
  earlier boss) that keeps throwing itself at the Last City seawall. Juno is on the radio the whole fight.
- **Attacks:** a big wave telegraphed from the horizon (hold on: stand in the middle of the raft); throws pieces of
  the old bosses (one attack each from Acts I–IV, a short "best of"); splits into two smaller waves.
- **How to win:** the seawall has 3 floodgate pumps; between waves Juno opens one ("Now! Pump two!"): hit the
  glowing core inside the wave while the pump pulls it apart. Three pumps = the Breaker falls flat.
- **Reward:** the gate opens: ending cutscene, run ends, rewards that carry over (design.md §3).

## 5. The ending (Last City)
- The gate opens. Inside it is dry, small, crowded, and real: gardens on roofs, kids, a market.
- Juno meets the crew at the radio mast: she's younger than she sounded and has been reading the same broadcast for
  years, not sure anyone was listening. "You made it. Most don't. Tell the next ones."
- Last shot: the crew's raft tied up at the dock, the drowned world behind it, the water a little lower.
- Then the run-end screen: new relic, carry-over rewards. A new run starts at day 1 with the same intro (players
  can skip it).

## 6. Cutscenes needed (all through `CutsceneService`, defs in `src/shared/Cutscenes.luau`)
| Id | When | Who builds it |
|---|---|---|
| `Intro` | fresh run, day 1 (replaces the 4 intro panels) | B ("Story cutscenes") |
| `ActII`..`ActV` | harbor starts a new Act (camera on the raft + radio caption) | B ("Story cutscenes"), Act II first |
| `Boss1`..`Boss5` | boss intro: 3–4 shots of the landmark, the boss waking, its name as a caption | with each boss (A for Act I) |
| `BossWin1`..`5` | short: the boss sinks, the harbor lights up | with each boss |
| `Ending` | after the Breaker | last |
