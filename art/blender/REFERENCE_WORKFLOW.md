# Mandatory Side-by-Side Reference & Animation Workflow

This checklist is **mandatory** for every 3D model and animation created or updated in `art/blender/`.

## 1. 3D Models (Before Export or Upload Request)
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
