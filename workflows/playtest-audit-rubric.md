# Strict Pass/Fail Audit Rubric & Eval Gate

> **Purpose:** Eliminate vague "looks good" / 1–5 vibe ratings. Every code, asset, UI, or gameplay change is judged by **observed evidence before verdict**, deterministic gates first, and **binary Pass/Fail** criteria.

---

## 1. Binary Pass / Fail Criteria

| Gate | PASS Condition | FAIL Condition (Automatic Reject) |
|---|---|---|
| **Deterministic Build** | `rojo build default.project.json` and `rojo build tools/test.project.json` both exit `0` **after the final edit**. | Any non-zero exit code, syntax error, or un-rebuilt edit. |
| **Runtime Console** | Studio Output during Play mode has `0` Lua errors (`attempt to index nil`, `attempt to call a nil value`, infinite yield). | Any runtime error or stack trace in Client or Server Output. |
| **Visual Grounding & Orientation** | Verified via `screen_capture` (and bounding-box/part-Y checks): props sit flush on terrain/roofs (`|gap| <= 0.5`), upright (`UpVector.Y > 0.8`), facing `-Z` forward. | Any prop floating, sunken, sideways/Z-up, or uncaptured ("assumed from code"). |
| **World Storytelling, Lighting & Thumbnail Clarity** | Coastal pilings extend below `Y = -8`; flooded landmarks read clearly; `Lighting`+`Atmosphere`+post-FX+ambient audio match mood; menus/UI show bespoke cohesion (no default grey slop) and focal clarity even downscaled to mobile thumbnail size. | Floating stilt buildings, generic grey placeholder UI/slop, washed-out lighting, or cluttered unreadable captures. |
| **Camera & Cutscene Continuity** | No cross-map camera drag (`dist >= 45` dips/cuts cleanly); no FOV pop between consecutive beats; 1P/3P swim transitions match `CameraView` rules. | Whip-pan across map, FOV snap-out/zoom-in pop, or `CameraView` listener crash. |
| **Gameplay & Boss Verification** | Tested live in Play mode (teleport/spawn/equip/combat) with `screen_capture` + Output proof. | Marked "verified" based only on reading config/service code. |

---

## 2. Contrastive Examples (Accepted vs. Rejected)

### Example A — Reporting a Fix
- **REJECTED (Vague / Guessing):**
  > "Fixed `CityView.client.luau` so `CoastalHouseFacade` and `CoastalTornRoof` are upright and grounded. Looks good!"
  *(Why rejected: no Studio coordinate check, no `screen_capture`, missed `WorldPivot` rotation override.)*
- **ACCEPTED (Evidence-First + Binary):**
  > "Inspected `workspace.CityView` in live Play mode: `CoastalHouseFacade` had `FacadeBaseSkirt` at `Y=-3.9` and `AwningBracket_0` at `Y=+7.0` (upright); `CoastalTornRoof` had `gap=-0.10` on `RoofEaves`. **PASS** on coordinate grounding; **FAIL (Unverified visually)** until `screen_capture` confirms it."

### Example B — Anti-Yes-Man Review
- **REJECTED (Agreeing with framing):**
  > "Yes, everything in `HeldPose` and `CameraView` is working now."
- **ACCEPTED (Strict Reviewer):**
  > "Top 3 defects/gaps observed before verdict:
  > 1. `CameraView.client.luau:127` called non-existent `HudBus.OnState` (crashed before `FirstPersonBody` registered).
  > 2. `HeldPose.client.luau:192` omitted `lastAnim = {}`, crashing at line 132.
  > 3. 3P Blorp Blaster has not yet been `screen_capture`-verified in Play mode (**FAIL** until captured)."

---

## 3. Mandatory Audit Sequence
1. **Deterministic Gates First:** Run `rojo build` + static `Select-String` checks before any subjective judgment.
2. **Observe Before Verdict:** Write out exact file paths, line numbers, Studio Output lines, and `screen_capture` observations **before** issuing `PASS` or `FAIL`.
3. **Zero Unverified Passes:** Any item not directly observed in Studio Output + `screen_capture` after the final edit MUST be labeled **FAIL (Unverified)**.
