# Roblox Luau Feature & Bugfix Workflow

Repeatable checklist for writing or fixing Luau gameplay systems, UI, and services cleanly on the first pass.

---

## 1. Respect Architecture Boundaries
- **Repo is Source of Truth:** Edit `.luau` files under `src/` (Rojo syncs to Studio). Never edit scripts directly inside Studio.
- **Server Authority:** Clients send intent over `RemoteEvent`/`RemoteFunction`; server validates distance, cooldowns, ownership, and game state.
- **Service Structure:** One `ModuleScript` per server system in `src/server/Services/` exporting `Init()` (no yields) and `Start()`.
- **Data in Config:** Put tunable numbers, colors, animations, and asset IDs in `src/shared/Config.luau`—not hardcoded inside loops.
- **Preserve Line Endings:** Check CRLF vs LF (`edit_file` preserves line endings cleanly).

## 2. Project-Specific Pitfalls (Check Before Editing!)
- **Swapping Animations vs Default `Animate`:** Custom character loops (`Swim`, `Idle`, `Sprint`) MUST run at `Enum.AnimationPriority.Action` or higher (and stop conflicting `Movement` tracks) so Roblox's default `Animate` script doesn't blend/fight them.
- **Upgraded R15 Joints:** Never assume `Motor6D`—use `Shared/JointUtil` and `RunService.PreSimulation` when offsetting `AnimationConstraint` joints.
- **Camera vs Character Orientation:** Follower pets, aim indicators, and billboards must strip pitch/roll (`flatYaw`) from `HumanoidRootPart.CFrame` so swimming/tumbling never flips them into the camera, and fade `LocalTransparencyModifier` near the camera or in `LockFirstPerson`.
- **Water Level Truth:** `Terrain` water voxel top is `Y = 0` (`SURFACE = Config.RAFT_DECK_Y + Config.WATER_SURFACE_OFFSET = -0.7`), *not* raft deck `Y`. Submerged structures (docks, stadium landings, walls) need foundations extended down below swim depth (`Y <= -8` to `-10`) with `CanCollide = true`.
- **ScaleTo vs Client Rigs:** Do not call `body:ScaleTo()` on server boss models that should stay intact while sinking during cutscenes.
- **Cutscene HUD Hygiene:** Any persistent `ScreenGui`, `BillboardGui`, or edge marker loop must check `player:GetAttribute("InCutscene") ~= nil` and hide cleanly during movies.
- **Spawned Crew / NPC Grounding:** Always snap spawned NPCs/helpers to an *actual existing floor `BasePart`* (e.g. `Foundation`), never extrapolated grid math that could place them on open water.
- **Water Surface & Underwater Camera Gates:** Use shared `WaterFx.Top(pos)` height math (not per-frame water raycasts) to keep boats, floating salvage, and swim foam synchronized; gate underwater `Blur`/`ColorCorrection` by `Camera.CFrame.Position` vs the waterline (respecting `FruitClearWater` and `SwimCamAboveWater`), never character root alone.
- **Raycasting, Shapecasts & Gun Feel:** Configure `RaycastParams` explicitly (`FilterType.Exclude`, `RespectCanCollide = true`, `IgnoreWater`) and use `Workspace:Spherecast` for wide melee/dash/projectile clearance; keep weapon recoil, tracers, and viewmodel/3P timing data-driven in `Config` (`HeldPose.client.luau`, `GunService`).
- **Animation Dynamics & Cached UI Tweens:** Author animations with anticipation, weight/non-linear easing, follow-through, and clear silhouettes from real references (`docs/mocap-workflow.md`). For UI micro-animations, cache each element's base `Size` and `Position` **once** before tweening (`Hover`/`Hold`/`Release`/`Panel` with `Back`/`Quad`/`Elastic`/`Quint`) so rapid inputs never cause permanent size drift.
- **Retention & Value-First Monetization:** Keep onboarding <30s to first core action (`AnalyticsFunnelService`) and ensure optional Robux offers (clutch revives, cosmetics) never lock core gameplay progression.

## 3. Post-Edit Verification (Mandatory)
1. **Compile Check:** Run `rojo build` to confirm `default.project.json` and all `.luau` files build with zero errors.
2. **Isolated Playtest:** Follow `CLAUDE.md` — build/open isolated test place (`powershell -NoProfile -File tools/test-place.ps1`), press Play via Studio MCP, test affected mechanics, inspect console output (`get_console_output`), and capture a screenshot (`screen_capture`).
3. **Update `docs/lessons.md`** for any new engine or codebase gotcha before finishing.
