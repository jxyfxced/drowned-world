# Roblox Studio 3D Import & Wiring Workflow

Standard procedure for importing `.fbx` models from `art/blender/exports/` into Roblox Studio without losing textures, physics stability, or Rojo sync.

---

## 1. Upload / Insert Model into Studio
- **Preferred:** Use Studio's **Asset Manager / Import 3D** (`File -> Import 3D`, or `open_cloud_invoke` if Open Cloud credentials are within limits).
  - *Note:* If `open_cloud_invoke` fails with header/key length errors, do **not** improvise workarounds—have the user import the `.fbx` via Studio `File -> Import 3D` and notify when inserted.
- Confirm the imported `Model` exists in `Workspace` (or `ReplicatedStorage.Assets`) before inspecting.

## 2. Post-Import Inspection & Repair (`execute_luau` via Studio MCP)
Run a single clean Luau verification pass over the imported `Model`:
- [ ] **Anchoring & Collision:**
  - Static props / landmarks / `ReplicatedStorage.Assets` templates: set `Anchored = true` on every `BasePart` (moving an unanchored model to `Assets` can corrupt physics or fail placement checks).
  - Follower pets / client-only skins (`Companion_*`): client script clones and sets `CanCollide = false`, `CanQuery = false`, `CanTouch = false`, `CastShadow = false`.
- [ ] **Material & SurfaceAppearance Audit:**
  - Verify `SurfaceAppearance` `ColorMap`, `NormalMap`, `RoughnessMap` are distinct per part/material and not fallen back to placeholder plastic.
  - Ensure metallic sheen doesn't wash out albedo (avoid accidental high `MetalnessMap` on organic skin/wood).
- [ ] **Pivot, Scale & Orientation:**
  - Verify `Model:GetBoundingBox()` extents match expected stud dimensions in `src/shared/Config.luau`.
  - Verify front faces `-Z` in Model space and bottom rests cleanly (`minY == 0` locally when grounded).
- [ ] **Placement & Environmental Grounding:**
  - Move template assets into `ReplicatedStorage.Assets.<AssetName>`.
  - Place world landmarks strictly inside `Workspace.Map.<Act>.<Area>` with required `CollectionService` tags/attributes.
  - **Coastal & Underwater Layering:** Extend coastal pilings/foundations below swim depth (`Y <= -8`) so storm-surge buildings never float; dress underwater zones in foreground/midground/background depth layers under ~600 parts per scenery landmark, keeping stylized terrain shorelines and hero props palette-coherent.
  - **Lighting & Atmosphere Stack:** Verify `Lighting` (`ClockTime`, ambient contrast), `Sky`, `Atmosphere` (`Density`, `Haze`, `Color`, `Decay`), post-processing (`Bloom`, `ColorCorrection`, `SunRays`, `DepthOfField`), and `SoundService` ambient loops complement the area without washing out readability.

## 3. Code & Rojo Sync Verification
- Never leave scripts inside Studio—ensure all loading/cloning logic lives in `src/`.
- Verify template discovery with `search_game_tree` and visual appearance with `screen_capture`.
- Run `rojo build` in the workspace before running Play mode checks.
