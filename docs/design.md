# Drowned World — Game Design

## 1. Pitch
A modern world after a great flood. Crews of 1–4 build and sail a raft toward the **Last City**,
500 in-game days away. Fish, scavenge, survive night mimics, and raid — or be raided — during
**Blood Tides**. Every 100 days is a new **Act**, ending at a **harbor** and a boss.
**Every server is a fresh run** (brother A, 2026-12-09): like 99 Nights, you start at day 1 each time you join a new
server; the voyage itself is not saved between servers. The story is the same for everyone.
**A run is 100 days; you can keep going to 500** (brother A): surviving day 100 (beating the Act I boss) is a
**win** — big "YOU WIN! 100 DAYS" screen, Pearls, and two buttons: **KEEP GOING** or **BACK TO DOCK**. Crews who keep
going sail on through Acts II–V; reaching the Last City at day 500 is the true ending. One crew can win while other
crews in the same server are still on the way.

## 2. Core numbers (draft — tune in playtests; live values in `src/shared/Config.luau`)
| Thing | Value | Why |
|---|---|---|
| One in-game day | ~4 real minutes (night ≈ 1 of them) | A run is 100 days (~6.7 h, win at the Act I boss); keep going up to 500 for the full story |
| Players per server | 16–24 (4–6 crews) | Enough crews for raids without chaos |
| Crew size | 4 | |
| Alliance | 2 crews | |
| Relics | 1 per player per run, chosen at run start | |
| Act length | 100 days, ends at a harbor + boss | 5 Acts = 500 days |

## 3. Loops
- **Minute to minute:** grab floating debris, fish, craft, patch and expand the raft, keep hunger/thirst/health up.
- **Each day:** gather, build and go out exploring from your deck in daylight; defend against mimics at night; surviving the night = +1 day.
- **Each Act:** beat the boss, reach a harbor (safe stop, rest, trade) → new region (new loot, fish, threats); mimics get harder.
- **Whole run:** day 100 = **you win** (keep going or back to the Dock); day 500 at the Last City = the true ending: ending cutscene for your crew, rewards that carry over, back to the Dock. Others in the server keep playing. Dying out = back to the Dock with rewards for the days you made.

## 3b. What makes it fun (plan, 2026-12-09; not proven until play-tested)
**Rule from brother A: nothing is locked.** Everything in the game is available to do from the start; you just
have to do it. Harder things are harder only because of difficulty (tougher enemies, rarer materials, further to
sail), never because of a level lock, a day lock, a timer or a paywall. So: every recipe shows from minute one
(you need the materials); every optional challenge is there for anyone brave enough; no "unlocks at day 30".
The story order stays (Act bosses come at each 100-day mark so the mystery makes sense).
1. **First 5 minutes:** PLAY → on the raft in ~10 s; 15 s skippable intro, the rest over the radio while playing. A
   crate drifts to you with a glowing arrow; a mini goal is always on screen. Helped along, never handed out: the
   first fish and first good find are *easy*, not automatic. Night 1 is short and gentle. Dawn: big "DAY 2!" banner
   + Pearls.
2. **A small reward every minute:** every pickup pops, sparkles and sounds; crates can glow in rarity colours;
   "NEW!" the first time you find any fish/item; Fish Index fills in.
3. **Two kinds of bosses** (brother A, 2026-12-09):
   - **Story bosses** (5): arrive on the day marks (100, 200 ... 500) and tell the mystery (story.md §4).
   - **Biome bosses:** one lives in a landmark in every biome, visible from far away, open from the moment you are
     in that biome. You fight it when *you* decide. Each needs **jobs** done first (find its bait, craft the right
     tool, light its beacons...). **Harder bosses need more jobs, and jobs take time, so the days add up by
     themselves**: no lock, just work. Easy one: 1 job (a day or two). Hardest: 5 jobs (weeks of days). Better loot
     and a trophy for the raft the harder it is.
   - **Other optional hard things:** treasure wrecks guarded by big mimics, deep-water and night fishing for rare
     fish, storm fronts full of crates.
   - **Harder monster raids after day 100** ("Deep Tides"): for crews who keep going, some nights a much bigger
     wave of Hollow creatures attacks the raft, with a warning first. Crew-vs-crew Blood Tides work from the start
     as before.
4. **Show off:** boss trophies mounted on the raft (Shellback's claw), flags, sail colours and raft skins for
   Pearls, your pet on deck, best day over your head at the Dock. Cosmetics are earned by doing things, visible to
   other crews.
5. **Come back:** a daily gift at the Dock (streak calendar), a weekly sea event with a limited flag (the AIs
   build the system; the brothers switch events on when they publish).
**How we check:** every "Play our game" session times how long until the first fun moment and lists every
stretch over a minute where nothing happens; those get fixed first (docs/playtest.md).

**8. Few things to want (brother A, 2026-12-09).** A player always knows the one thing they want next. At most 12
kinds of item in Act I and at most 4 new kinds per later Act; before adding an item, merge or cut one. A pinned
"Next" card shows the next thing to make as pictures. Rare finds are trophies or trade-ins, not more recipe parts.

**9. Under the water (brother A, 2026-12-09).** The drowned city is below you and you can go there: dive from the
raft, an air bar, drowned streets under every place, rare items and underwater bosses. Open from minute one;
deeper is harder (less air, darker, tougher creatures), never locked.

**10. Your raft is a base (brother A, 2026-12-09).** You start on 5 big pieces in a plus shape, not one small floor.
The middle piece holds the Supply Bench: it shows your materials and it is where you craft building pieces and
machines. Machines (Water Still, Grill, Catch Net, Radio) are worked by hand at first; a rescued helper can run one
for you. Coins, the money of this run, buy machine levels (3 each). So the raft grows in three ways a kid can see:
bigger (pieces), smarter (machines), busier (helpers).

**11. The trader boat (brother A, 2026-12-09).** Every 3 nights a trader visits for one day and sells a shelf of
6 things for Coins (food, healing, raft repair, a safe night, a machine level, one rare special), each with a limit
per run; buying him out takes real saving. Buy him out and he returns as a friend: a gift, a better shelf, and he helps
defend that night. Something to save Coins for and a visit to look forward to.

**12. Two kinds of money.** Coins = this run only (machines, trader). Pearls = kept forever (looks, trophies).
Never a third.

**13. Surprises (AI-picked).** Supply drops, storm nights, treasure bottles, the whale, a chest every dawn: short
events so no two days feel the same.

**14. Your deck stays in one place (brother A, 2026-12-09).** The raft is home, like the camp in the forest games:
it does not move while you play. You swim, dive or row out to the places around it and come back before night;
the trader and the surprises come to you. Near places are easy, far ones are harder. Only between Acts does the
deck move, in a short cutscene, to the next region on the way to the Last City.

## 4. Saving: what carries over (fresh run each server)
The run (raft, day, items in the run) is **not** saved between servers. Leaving and rejoining the **same** server
within a few minutes puts you back (Rejoin task). **ProfileStore saves only what carries over** between runs:
best day reached, wins, Pearls (earned each run: more for more days, ×day multiplier banner like 99 Nights),
Fish Index, Ship's Log pages and bottle notes found, your pet, cosmetics/unlocks bought with Pearls. Same for
everyone, simple to understand: "every voyage starts fresh, but you keep your treasures".


## 4b. Lobby: "The Dock" (rebuilt 2026-12-09 on brother A's ask: "everyone in the lobby can press play and join a countdown before their game starts ... classes, leaderboards"; research `docs/research/study-lobbies-classes.md`)
Like the hits (99 Nights' boats, DOORS' elevator): a small, bright harbor where everyone waits ~1 minute, then sails.
1. **You arrive on the Dock** (Sunny Bay Marina's rescue dock). The game screen is hidden; one big goal at the
   bottom: **"Step on a boat ⛵ to play!"** Over every head: your job icon + best day (`🛡️ Day 37`).
2. **Rescue boats are the Play pads.** One boat per slip (Map.Lobby.Dock `LobbySlip`, 6). Walk up the gangplank:
   you're aboard. The sign says `2/4 · Go in 12`; a card shows the count, a big timer and a red **Leave boat**
   button. The first one aboard starts a **20 s** countdown; a full boat (4) leaves in **5 s**. Beeps for the last 5,
   a horn at 0. Walk off = leave.
3. **At 0 the boat's players become one crew** (first aboard = captain) and go to their raft; the intro plays, the
   day clock, hunger and saving start. Solo = board alone and wait. Friends = board the same boat.
4. **Jobs (classes):** a button on the left (`🎣 Fisher`) opens 3 cards, all free, one perk each, no numbers shown:
   🎣 **Fisher** (fish bite faster), 🪓 **Scavenger** (break in faster), 🛡️ **Guard** (hit monsters harder). The pick
   is saved; the last pick is the default. (More jobs later only if each stays one easy perk; max 3 per screen.)
5. **Leaderboard board** on the Dock swaps every 8 s: 🏆 **Best Day** and 👑 **Wins** (top 5, global; this server if
   the DataStore is down). The player list shows Best Day too.
6. **Rejoin:** a player whose crew is still at sea in this server skips the Dock and goes back to the raft.
**Phase 1 (now):** the Dock is an area in the same place. **Phase 2 (brothers: publish a lobby place):** boats
teleport the crew to a fresh game server. A **Pro** boat for harder servers can come with Phase 2.
**Run goals (in the game, top-right):** 🗺️ places found x/10 and 👑 bosses beaten x/2: two things every crew can
finish in a full run or a speed run. Places stay a grey ❓ on the compass and markers until your crew reaches them.

### 4c. Lobby v2: "Sunny Bay Marina" (A-AI 2026-12-09; brother A sent 99 Nights lobby screenshots: "add all features and
redo lobby completely, domes should be way larger to fit amount of people able to be in one run")
What 99 Nights' lobby has and what we take (✅ build / ⏸ later / ✖ not for us):
- ✅ **Big queue spots with a count**: our two domes grow to fit a whole run (radius 20 studs, ~40 players). Each has
  a real board on posts above it (no floating labels that pile on top of each other): `🌊 EVERYONE · 12/40 · Go in 14`.
- ✅ **A street/plaza you walk around** while you wait: sand plaza and boardwalk by the sea, palm trees, lamp posts,
  bunting, benches, a lifeguard tower, the marina arch, a ferry moored behind each dome. Built by code (LobbyWorld),
  Studio AI meshes for the props.
- ✅ **"Based on a true story" panels**: a news wall by the spawn, 4 dated clippings that explain the story in 4 lines
  (March 14 party and drill → 2:15 pm the sea came up → driftwood that moves → "We are dry. Sail east").
- ✅ **Days over every head** (`🎣 📅 12`): job icon + best day.
- ✅ **Leaderboards**: 3 boards side by side: 🏆 Top Days, 👑 Wins, ⭐ Your Stats (best day, wins, pearls, fish caught,
  monsters beaten, badges).
- ✅ **Daily quests** (board + panel): 3 a day, the same for everyone (by date), easy words ("Catch 5 fish"), progress
  counts in the run, tap Claim on the Dock for Pearls. Reset at midnight UTC.
- ✅ **Badges** (panel): survive 10/20/30/50/100 days, beat Shellback, beat Big Sal, catch 25 fish, find every place,
  beat 25 monsters, win a run. Saved; shown grey until earned. (Real Roblox badges need badge ids from a brother.)
- ✅ **Settings + Codes** (gear button): music on/off, sounds on/off, a code box (codes give Pearls once each).
- ✅ **Pearls counter** bottom-left (our gems).
- ✅ **Crew Jobs shop**: a booth you walk into; it opens the 3 job cards (all free; kids rule: max 3 choices).
- ✖ **Paid classes / class levels**: "nothing is locked" (CLAUDE.md), so jobs stay free and flat.
- ⏸ **Robux offers** ("Plushy, Get Now!") and **event countdowns**: wait on the brothers (Robux, live events).

## 5. Blood Tides (raids) — fairness rules
- Raids happen **only** during Blood Tide windows: warning → raid window → cooldown.
- **No offline raids:** a raft only exists while its crew is in the server.
- Raids can take **part of stored resources only** — never relics, never the raft core.
- Harbors are safe zones. Allied crews cannot damage each other.
- **Mixed servers:** a crew can only raid crews within 1 Act of its own (a day-400 crew can't raid a day-20 crew);
  veterans can still ally with, trade with and help newer crews. Pro servers have no such limit.

## 6. Open questions (decide together)
- **Crews at different days in one server.** The server has one day/night clock, but each crew
  has its own day count (each crew starts at day 1 when it sets sail). **Decided (brother A, 2026-12-09): crews of
  every day meet**; one crew can win while others are still sailing. Fairness: see §5.
- How does a crew "sail" — shared ocean that scrolls, or teleport between ocean zones per Act?
- Exact relic list and what each does.
- What carries over between runs (cosmetics? starting bonuses?) — keep bonuses small.

## 7. Monetisation
- Cosmetics: raft skins, flags, sails, emotes. Maybe a few convenience passes (extra storage).
- **Never** sell raid power or relics. Research: pay-to-win and slow-earning premium currencies
  (99 Nights' rotating class shop) are what players in this genre complain about most.

## 8. HUD and menus
Roblox reserves the top-left (its menu/chat buttons). Mobile has the joystick bottom-left and jump bottom-right.
- **Top-centre:** `DAY 137 / 500 · ACT II` + small sun/moon dial. Compass strip below → Last City and nearest harbor.
- **Blood Tide warning:** red timer under the day counter only when a window is close; pulses during it.
- **Left, under the Roblox bar:** 4 crew portraits with health + alliance badge.
- **Middle-left:** health, hunger, thirst bars — fade when full. Max 3 meters.
- **Bottom-centre:** 6-slot hotbar; relic slot to its right with a distinct frame.
- **Right edge (PC):** Inventory (G), Craft (C), Build (B), Logbook/Fish Index (H), Map (M), Crew (P). Shop = small icon at the bottom.
- **Mobile:** Use/Fish, Build, Attack in an arc around jump; menus in one expandable button.
- **Objectives:** one line under the compass ("Patch the raft 2/4"); 3D arrow in the world that goes away after Day 3.
- **Night mimics:** no HUD element — darker screen edges and sound.

## 9. Research notes (web only, Dec 2026 — not first-hand)
| | 100 Days at Sea | 99 Nights in the Forest | Fisch | Dead Rails |
|---|---|---|---|---|
| Players at once | ~22K (Nov), peak ~81K | ~110K (Nov), peak 14.2M | ~113K (Dec), peak ~510K | ~20–25K (Nov), peak ~64K |
| Rating | ~97% | ~90.5% | ~91% | ~92.5% |
| Teaches by | Lobby tutorial: build first raft | No tutorial (complaint) | — | Hard for newcomers (complaint) |
| Sells | Pearls, classes | Diamonds, classes | 6 game passes | Bonds, classes |

**Copy:** learn-by-doing tutorial (100 Days), one-key menus + radial quick access + silhouettes for
uncaught fish (Fisch), big day counter (99 Nights).
**Skip:** rotating class shop with slow premium currency; anything that sells raid power.
**Still to do:** first-hand look at each game's HUD, fonts, colours, settings and mobile layout.
