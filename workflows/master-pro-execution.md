# Master Pro-Level Multi-Agent Execution Workflow (`drowned-world`)

> **Standard:** Quality over speed. Every task, asset, biome, boss, UI, and mechanic must reach **pro-level consistency down to the brim detail**, verified with zero errors before finishing.

---

## Phase 0 — Mandatory Resource Pull & Relearn (Never Skip)
Before writing a single line of code or generating any asset, every agent MUST read and pull all project resources fresh:
1. **Core Rules & Docs:** `CLAUDE.md`, `art/blender/REFERENCE_WORKFLOW.md`, `docs/handover.md`, `docs/tasks.md`, `docs/decisions.md`, `docs/art-style.md`, `docs/map.md`, `docs/story.md`, `docs/lessons.md`.
2. **All Workflows & Transcripts:** Every file in `workflows/` (`README.md`, `WORKFLOW_TEMPLATE.md`, `roblox-feature-bugfix.md`, `roblox-studio-import.md`, `blender-3d-asset.md`, `playtest-video-audit.md`, `playtest-audit-rubric.md`, `playlist-ai-adaptation-sheet.md` + `.csv`).
3. **All Visual References & PDFs:** Active PDFs (`Photo.pdf`, `zerg hq.pdf`, `master handover.pdf`, `readit12152026.pdf`, `How to Make 3D Story Shorts with Claude Step-by-Step Guide.pdf`), `art/blender/refs/`, `C:\drowned-world\art\blender\pbr_library\`, user-uploaded images, and **live Roblox game thumbnails** (`https://www.roblox.com/games/96344394954453/`).

---

## Phase 1 — Strict Image Generation Rule (`Google Flow` + Attached References)
1. **ONLY use the Google Flow website (`https://flow.google.com` / `google.com/flow`)** to generate images (turnaround sheets, biome concepts, character sheets, thumbnails). Never use off-site or generic image generators when Google Flow is available.
2. **ALWAYS attach direct visual reference images directly into the prompt** (live Roblox thumbnails, user model sheets, existing turnarounds). Never generate unreferenced concepts from text alone—references guarantee 1:1 visual fidelity.
3. **No unrequested green radiation mist/sludge** on characters or environments unless explicitly requested by the user.

---

## Phase 2 — 3D & Thumbnail Pipeline (`Google Flow -> Blender 5.3 -> Roblox`)
1. **Concept & Turnaround:** Generate 3-view turnaround (`FRONT`, `SIDE`, `3/4`) in **Google Flow** with direct references attached.
2. **Blender 5.3 PBR & Rigging (`art/blender/scripts/real/*.py`):**
   - Sculpt/model to exact reference silhouette and blocky R15/game proportions.
   - Apply `Subdivision + Displace` and real 4-map CC0 PBR textures (`Color`, `Normal`, `Roughness`, `Metalness`, `AO`).
   - Full armature rigging with **0 unweighted vertices** (`unweighted=0`) and NLA animations (`Idle`, `Walk`, `Attack`, `Roar`, `Weak`).
   - Inspect Blender 3-view PNG renders (`*_front.png`, `*_side.png`, `*_3quarter.png`) or 2K `2560x1440` Cycles thumbnail renders **side-by-side against the reference** before exporting `.fbx`.
3. **Roblox Open Cloud & Studio Wiring:**
   - Upload `.fbx` via `open_cloud_invoke` (`creator.userId = "108805097"`), poll until `done = true` + `Approved`, then wire the new Asset ID into `Config.luau`, `CineOrigins.luau`, and `ReplicatedStorage.Assets`.

---

## Phase 3 — World, Ecosystem & Gameplay Non-Negotiables
1. **Biome & City Scale:**
   - Never ship plain flat rectangle baseplates or floating structures.
   - Anchor every marine structure down to `Y <= -42` with seabed foundations, coral reefs, sunken city ruins, and Atlantis domes (Atlantis stays pristine; overwater city shows 3-tier tsunami devastation).
   - Keep biome borders separated so biomes never collide or merge awkwardly.
2. **10x Ecosystem Density (Rich, Spread, Zero Lag):**
   - Underwater: Coral gardens, reefs, algae, golden kelp/seaweed, fish schools, sharks, sea lions, manta rays, turtles, jellyfish, and easy-to-kill mutated little sea critters (`MutantPuffer`, `GlowingSnapper`) spread across wide `ViewRadius` (`360` studs) with non-colliding decorative parts (`CanQuery = false`, `CanTouch = false`, `CastShadow = false`).
   - Land: Scaled iguanas and stray dogs per landmark with wake/sleep range culling for zero lag.
   - Dynamic Water Reactions: Iguanas swim (`1.15x`); dogs & mutants struggle, splash, take periodic drowning damage, and take `1.5x` vulnerability damage in deep water.
3. **Raft & Boat Rules:**
   - **Zero Boats on Rafts:** `BoatSim.OpenWater`, `BoatSim.Blocked`, and `BoatService.mooring` enforce hard XZ bounding-box exclusion around every raft in `workspace.Rafts` so boats/ships/vehicles **never** spawn on or climb onto any raft.
   - **Automatic Raft Defenses:** All raft-mounted weapons (`HarpoonTurret`, `PlasmaTurret`) target and fire automatically at hostiles once placed (`RaftService.luau`).
   - **Bag vs. Hand Rule:** Materials and boats stay in the Bag grid; only usable tools/weapons equip to the hotbar/hand.
4. **Boss Combat & Cutscenes:**
   - 5-move boss patterns + `ComboNext` + `PowerUp` roars with henchmen emerging from the cave floor.
   - Loose multi-axis limb articulation + dynamic eye/head tracking toward players (`JointRig.luau`, `SantaBoss.client.luau`, `UpdateBosses.client.luau`).
   - Full-scale cave-approach war-call cutscenes with strict `InCutscene` player invulnerability.

---

## Phase 4 — Parallel Multi-Agent Swarm & Verification Gate
1. **Partition by Non-Overlapping File Ownership:**
   - *Agent A (World & Ecosystem):* `Config.luau` (ecosystem/world), `BiomeWorld.luau`, `SeaFloorView.client.luau`
   - *Agent B (Combat, Turrets & Boats):* `RaftService.luau`, `BoatService.luau`, `BoatSim.luau`, `UpdateBossService.luau`, `SantaBossService.luau`
   - *Agent C (Google Flow & Blender Art):* `flow.google.com` + `art/blender/scripts/real/*.py` + `CineOrigins.luau`
   - *Agent D (Verification & Playtest):* Rojo builds, Studio Playtest, `get_console_output`, `screen_capture`
2. **Mandatory Final Gate (After Last Edit):**
   - `rojo build default.project.json -o build.rbxl` -> `MAIN:0`
   - `rojo build tools/test.project.json -o test.rbxl` -> `TEST:0`
   - Live Studio Playtest (`start_stop_play`) -> `0` Luau script errors
   - `save_place` in Studio + `git commit` + `git push origin dev` (never push `main`, never `Alt+P` publish live).
