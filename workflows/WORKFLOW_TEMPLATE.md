# Universal Agent Workflow Template

Copy this structure into any project's prompt, plan, or runbook to reduce thrashing, avoid missed edge cases, and keep verification honest.

---

## 0. Task Framing (30 Seconds)
- **User Goal:** `<one sentence stating the desired outcome>`
- **Success Criteria (Observable):**
  - [ ] `<Behavior / visual / output check 1>`
  - [ ] `<Build / test / runtime pass check 2>`
- **Hard Constraints:**
  - **Pull ALL resources fresh every task (`CLAUDE.md` Rule #0):** read `CLAUDE.md`, `art/blender/REFERENCE_WORKFLOW.md`, `docs/lessons.md`, `workflows/*`, `playlist-ai-adaptation-sheet.*`, and any active PDFs / image refs before touching files.
  - **Pipeline for biomes, maps, models & thumbnails:** **Nano Banana 3 reference -> Blender 5.3 CC0 PBR + Displace (0 unweighted vertices; Cycles 2K for thumbnails) -> Roblox Studio (`open_cloud_invoke` / Import 3D)** with underwater foundations down to `Y <= -42`.
  - Never fabricate file paths, symbol names, or passing checks not directly seen in tool output.
  - Ship complete vertical slices ("done > perfect"): verify <30s time-to-fun onboarding, social/crew clarity, and funnel drop-offs (`AnalyticsFunnelService`) before adding extra scope (see [`playlist-ai-adaptation-sheet.md`](playlist-ai-adaptation-sheet.md)).

## 1. Locate Before Reading
1. Search for target symbols, error strings, or UI labels (`Select-String` / `rg`) instead of opening whole files.
2. Read only relevant functions/blocks (~50–120 lines at a time).
3. Record exact file paths + line numbers + root cause before editing.

## 2. Plan Minimal Atomic Changes
- Separate **Config/Data** from **Logic** (e.g. constants/tuning in config, behavior in modules).
- Fix the **root cause**, not downstream symptoms.
- Group edits cleanly by file so each file is edited once or twice, not five times.

## 3. Execute Cleanly
- Batch independent `edit_file` / `write_file` calls together.
- Preserve existing unrelated comments, line endings (`CRLF`/`LF`), and public interfaces unless asked to change them.
- Keep functions small, single-purpose, and free of duplicated logic.

## 4. Verify After Final Edit
- [ ] **Static / Build check:** Run the project compiler/builder (e.g. `rojo build`, `tsc --noEmit`, `pytest`, `cargo check`) *after* the last code edit.
- [ ] **Runtime / Visual check:** Exercise the changed path live (test harness, Studio Play, headless render, or CLI run) and capture proof (console output / screenshot).
- [ ] **Side-effect check:** Ensure no stray debug prints, temporary workspace files, or broken sibling callers remain.

## 5. Close Out
- Document any surprising pitfall discovered in `docs/lessons.md` (or equivalent).
- Report only verified file links, implemented behaviors, and exact test/build scope & results.
