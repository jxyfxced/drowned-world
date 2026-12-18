# Mandatory Side-by-Side Reference & Animation Workflow

This checklist is **mandatory** for every 3D model, biome, map piece, thumbnail, and animation created or updated in `art/blender/`.

## 0. Pull All Resources First & Follow `Nano Banana 3 -> Blender PBR -> Roblox`
1. Re-read `CLAUDE.md`, `docs/art-style.md`, `docs/lessons.md`, `workflows/blender-3d-asset.md`, `workflows/roblox-studio-import.md`, and `workflows/playlist-ai-adaptation-sheet.md` (video/transcript adaptations) plus any active PDFs/images before generating.
2. **Order for Biomes, Maps, Models & Thumbnails:**
   - First **ONLY use the Google Flow website (`google.com/flow` / `labs.google/fx/tools/flow`)** to generate visual concept/turnaround references in **Nano Banana 3**, and **ALWAYS attach direct visual references** (live Roblox thumbnails, model sheets, user-uploaded photos — never generate unreferenced).
   - Second build, sculpt, displace, rig (`0` unweighted vertices!), apply real CC0 PBR textures from `C:\drowned-world\art\blender\pbr_library\`, and render in **Blender 5.3 Cycles** (3-view PNGs for models; 2K `2560×1440` Compositor Cycles renders for thumbnails). Never skip Blender and upload raw 2D AI images or flat untextured grey/tan boxes.
   - Third upload/import into **Roblox Studio** (`open_cloud_invoke` / Import 3D) with full underwater foundations (`Y <= -42`) and verify visually in Play mode (`screen_capture`).

## 1. Real CC0 PBR Textures & Blender Displace Geometry
1. **No flat-painted boxes or uniform procedural bump walls.** Download and reuse real photo-scanned CC0 PBR texture packs (Poly Haven / AmbientCG) in `art/blender/pbr_library/` (Color/Diffuse, Normal, Roughness, Metallic, AO, Displacement/Height).
2. **Use Blender's `Subdivision` + `Displace` Modifier** driven by the real Height/Displacement map (then optimize/decimate to clean game-ready polycounts) so surfaces are **genuinely, imperfectly bumpy in 3D** — chipped stone, warped weathered planks, dented rusted corrugated iron, uneven mossy rocks, sagging roofs.
3. **Export full 4-map PBR (`ColorMap`, `NormalMap`, `RoughnessMap`, `MetalnessMap`)** so dry wood stays matte, wet algae and bare metal catch sunlight glints, and shadows fall accurately across every 3D ridge.

## 2. 3D Models (Before Export or Upload Request)
1. **Gather real reference images first** (front, side, 3/4, and close-up material details) of the exact real-world subject, animal, prop, or vehicle.
2. **Verify proportions, limbs, and grounding in Blender:**
   - Full, properly proportioned legs/lower body/wheels/base standing cleanly on `Z = 0` (Blender) / `Y = 0` (Roblox after FBX export), with no clipped or buried lower limbs.
   - Verify scale in studs matches `src/shared/Config.luau` and bounding-box metadata in `<Name>Real.json`.
3. **Render 3-view Blender previews** (front, side, and 3-quarter views) with lighting and PBR materials applied.
4. **Perform a side-by-side visual check** comparing the Blender renders directly against the real reference images:
   - Silhouette & proportions match
   - Limbs, head, torso, and accessories are complete and anatomically/mechanically sound
   - PBR Albedo, Normal, Roughness, and Metallic maps read cleanly (no flat untextured blobs)
5. **Only after passing the side-by-side check**, export the `.fbx` and request Roblox Studio Import 3D / upload.

## 2. Animations (Before Authoring or Export)
1. **Reference real video clips / motion references first** for every movement, walk/run cycle, attack, recoil, or weapon reload (motion reference only; never use copyrighted footage directly).
2. **Match real-world mechanics:**
   - Limb bending, joint limits, and foot plant/contact without floor clipping
   - Weight transfer, anticipation, follow-through, and timing
   - Mechanical weapon actions (magazine release/seat, slide/bolt/pump cycling, recoil recovery)
3. **Preview and verify** in Blender (and in Roblox Studio once uploaded) before marking done.
