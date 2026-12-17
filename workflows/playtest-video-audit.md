# Playtest Video & Screenshot Audit Workflow

Fast, evidence-first workflow to convert raw playtest recordings into exact root-cause code fixes.

---

## 1. Ingest & Extract Contact Sheets (Scratch Only)
Never place temporary video/frame dumps inside the repository; stage them in the conversation's temporary `scratch/` folder:
1. Probe duration & resolution (`ffprobe -v error -show_entries format=duration:stream=width,height ...`).
2. Extract **coarse montage sheets** first (e.g. 1 frame every 12–15s on a `4x3` grid) + `audio.mp3` if audio cues matter.
3. Extract **fine montage sheets** (e.g. 1 frame every 4s) for the full clip or flagged ranges.
4. For ambiguous HUD text, clipped geometry, or rapid cutscenes, extract **1–3 single full-resolution PNG frames** (`-ss <t> -frames:v 1`) and inspect with `read_file`.

## 2. Log Observable Defects Before Searching Code
Build a short defect table directly from the frames:

| Timestamp | Frame Ref | Observable Defect | Likely System |
| :--- | :--- | :--- | :--- |
| `~4:20` | `f_0420` | Boss mesh crushed horizontally on win | `BossService` / `BossRigs` |
| `~5:32` | `s_07 f12` | Swimmer clips under stadium landing | `AftermathService` (`buildStadium`) |

Ignore intentional mechanics (check code comments / `docs/design.md` before "fixing" intentional features like locked progression tiles).

## 3. Map Each Defect to Exact Code
- Search (`Select-String` / `rg`) for exact UI text, model names, `CollectionService` tags, or attribute names visible in the frame.
- Read only the relevant ~100-line sections; confirm *how* the bug occurs at runtime (never guess).

## 4. Fix & Verify End-to-End
- Fix root causes across `Config.luau`, `src/server/`, and `src/client/`.
- Run `rojo build` + isolated Studio Play test (`tools/test-place.ps1` + Studio MCP playtest & `screen_capture`) covering the exact repro scenarios.
- Update `docs/lessons.md` with any newly uncovered engine/pipeline gotchas.

## 5. Showcase & Trailer Capture Rules (Derek Lieu Method)
When recording playtest reels, devlogs, or store trailers from Studio captures:
1. **3-Act Line of Rising Action:** Start with a **Cold Open** (3–5s scroll-stopping hook), then **Act 1** (world & core survival goal), **Act 2** (escalating storm/mutant/boss tension), **Act 3** (climax montage), and **The Button** (final stinger/title + CTA).
2. **Gameplay-First Templates:** Use *Chronological Order* (Day 1 raft -> Storm night -> Boss lair) or *"In a World..."*; never interrupt the opening seconds with title cards or show cosmetics before proving the core loop.
3. **Show the Dream + Real Stakes:** Include near-misses, rescues, and real challenge rather than flat, effortless win clips.
