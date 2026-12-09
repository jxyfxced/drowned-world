# Drowned World — Game Design

## 1. Pitch
A modern world after a great flood. Crews of 4 build and sail a raft toward the **Last City**,
500 in-game days away. Fish, scavenge, survive night mimics, and raid — or be raided — during
**Blood Tides**. Every 100 days is a new **Act**, ending at a **harbor** where the run saves.

## 2. Core numbers (draft — tune in playtests; live values in `src/shared/Config.luau`)
| Thing | Value | Why |
|---|---|---|
| One in-game day | ~3–4 real minutes (night ≈ 1 of them) | 500 days ≈ 25–33 hours, so a run spans many sessions |
| Players per server | 16–24 (4–6 crews) | Enough crews for raids without chaos |
| Crew size | 4 | |
| Alliance | 2 crews | |
| Relics | 1 per player per run, chosen at run start | |
| Act length | 100 days, ends at a harbor save | |

## 3. Loops
- **Minute to minute:** grab floating debris, fish, craft, patch and expand the raft, keep hunger/thirst/health up.
- **Each day:** gather and sail in daylight; defend against mimics at night; surviving the night = +1 day.
- **Each Act:** reach a harbor → save → new region (new loot, fish, threats); mimics get harder.
- **Whole run:** reach the Last City at day 500 → run ends → rewards that carry over → pick a new relic.

## 4. Saving (harbor saves)
Saved per crew: raft layout (compact list of grid pieces), storage, day number, Act, each player's relic.
Use **ProfileStore** for player data. Save at harbors (and auto-save on leave so nothing is lost mid-Act).


## 4b. Lobby: "The Dock" (brother A asked, 2026-12-09; AI design call)
Not queue pads (0/5): our runs are long and saved, crews stay together, and **the raft is your progress**. So the
lobby is a harbor where every crew's raft is moored, and boarding a raft is how you join a crew.
1. **Arrive on the dock** next to *your own raft*, built from your save (new players: a small starter raft). A sign
   on the raft: captain's name, `DAY 137 · ACT II`, `Crew 2/4`, and Open/Friends-only.
2. **Crew up by walking aboard.** Step onto a raft whose crew is Open (or a friend's) = join that crew (max 4).
   Step off = leave. No menus needed; a small Crew panel (P) still works for invites.
3. **Voyage board on the raft** (captain only): *Continue voyage — Day 137, Act II* or *New voyage*. New players get a
   30-second dock tutorial first: place 2 planks, catch 1 fish, then cast off.
4. **Cast off:** the captain holds E on the mooring rope → 10 s countdown with a horn → short cutscene of the raft
   leaving the harbor mouth → the crew is in the open sea, day clock running.
5. **Around the dock:** Juno's radio tower playing the latest broadcast (story hook), a ship's-log board with the top
   voyages (highest day), record day over every head, a "Rejoin your crew" banner if your crew is still at sea,
   a shop booth later (brothers set products).
**Phase 1 (now, testable in Studio):** the Dock is an area in the same place; cast off sails the raft out.
**Phase 2 (brothers: publish + live test):** the Dock becomes its own lobby place; cast off teleports the crew
together (TeleportService) into a normal server where **all crews meet, whatever their day** (brother A: new and
veteran crews should see each other). Optional **Pro servers** (a Pro sign at the dock's harbor mouth) are the only
place matched by Act: harder Blood Tides, for crews that want fair fights.

## 5. Blood Tides (raids) — fairness rules
- Raids happen **only** during Blood Tide windows: warning → raid window → cooldown.
- **No offline raids:** a raft only exists while its crew is in the server.
- Raids can take **part of stored resources only** — never relics, never the raft core.
- Harbors are safe zones. Allied crews cannot damage each other.
- **Mixed servers:** a crew can only raid crews within 1 Act of its own (a day-400 crew can't raid a day-20 crew);
  veterans can still ally with, trade with and help newer crews. Pro servers (matched by Act) have no such limit.

## 6. Open questions (decide together)
- **Crews at different days in one server.** The server has one day/night clock, but each crew
  has its own day count. **Decided (brother A, 2026-12-09): crews of every day meet in normal servers**; only
  Pro servers match by Act. Fairness in mixed servers: see §5.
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
