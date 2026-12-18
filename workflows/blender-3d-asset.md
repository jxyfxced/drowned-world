# Blender 3D Asset & Animation Workflow

Mandatory checklist for creating or upgrading 3D meshes, props, characters, companions, and animations in Blender (validated on Blender 5.3 headless -> Roblox Studio).

---

## 0. Mandatory Nano Banana 3 -> Blender PBR -> Roblox Order
- [ ] **Pull All Resources First**: Re-read `CLAUDE.md`, `art/blender/REFERENCE_WORKFLOW.md`, `workflows/README.md`, `workflows/playlist-ai-adaptation-sheet.csv`, `docs/art-style.md`, `docs/lessons.md`, and PDFs (`How to Make 3D Story Shorts with Claude Step-by-Step Guide.pdf`, `C:\drowned-world\readit12152026.pdf`).
- [ ] **Strict Pipeline Order**:
  1. Generate/read the **Nano Banana 3** concept/reference image first.
  2. Build sculpted geometry + CC0 4-map PBR materials (`C:\drowned-world\art\blender\pbr_library\`) in **Blender 5.3**. Ensure **`0` unweighted vertices** on skinned FBXs and inspect 3-view PNGs before exporting.
  3. Upload to Roblox, place/wire in Studio, anchor structures down to the seabed (`Y <= -42`), and verify visually in Studio Play mode.

## 1. Reference & Scope Check
- [ ] Identify target object, real-world anatomy/silhouette, target scale in studs (compare with `src/shared/Config.luau`), and triangle budget (~800–3,500 tris for pets/props; up to 11,000 tris for hero landmarks).
- [ ] Check existing PBR packs in `art/blender/pbr_library/` before downloading/generating new textures.

## 2. Mandatory PBR & Geometry Rules
- [ ] **Real CC0 PBR + Surface Relief:** Never ship flat uniform color boxes. Use CC0 PBR maps (`Diffuse`, `nor_gl`, `Rough`, `Metal`, `Displacement`) from `art/blender/pbr_library/` or generated 4-map organic PBR PNGs.
- [ ] **3D Displacement:** Apply `Subdivision` + `Displace` modifier (driven by height/displacement map, then `Decimate` to game budget and `shade_smooth`) so silhouettes catch real shadows cleanly.
- [ ] **Direct Principled BSDF Links & Baked Procedural Looks:** Plug `ShaderNodeTexImage` **directly** into `Principled BSDF` `Base Color` (`sRGB`), `Roughness` (`Non-Color`), and via `ShaderNodeNormalMap` into `Normal` (`Non-Color`). Author procedural patterns (`Texture Coordinate -> Mapping -> Noise/Voronoi -> ColorRamp`) only as intermediates, and **bake** them to image files before FBX export—never leave `Mix`/`ColorRamp`/`Math` nodes between image textures and `Principled BSDF`, because the FBX exporter drops indirect texture links.
- [ ] **Node Wrangler / Texture Path Integrity:** Use consistent PBR colorspaces (`sRGB` Albedo; `Non-Color` Roughness/Normal/Metallic/Height) and verify zero broken/missing image paths (`File -> External Data -> Find Missing Files` / `img.packed_file` or valid `filepath`) before export so pink untextured faces never ship.
- [ ] **Unique Per-Material Texture Filenames:** Name every material's image files uniquely (e.g. `<AssetName>_<Part>_Diffuse.png`, `_nor_gl.png`, `_Rough.png`). *Never* reuse generic filenames like `Diffuse.png` across multiple materials, or Roblox Studio Import 3D will collapse textures across materials.
- [ ] **Coordinate Convention:**
  - Blender units: `METRIC`, `scale_length = 1.0` (`1 unit = 1 stud`).
  - Character/creature faces `-Y` in Blender (maps to Roblox `-Z` forward on FBX export).
  - Grounded cleanly at `minZ == 0.0` (feet/base sitting flush on floor, never sunken or floating).

## 3. Headless Build & 3-View Render QA
Run Blender headless (`"C:\Program Files\Blender Foundation\Blender 5.3\blender.exe" -b --factory-startup --python <script>.py`) to:
1. Verify direct PBR links (`verify_direct_pbr_links`).
2. Render **3 views** (`_front.png`, `_side.png`, `_3quarter.png`) to `art/blender/renders/`.
3. **Visually inspect every render PNG** using `read_file` (or image viewer) **before** trusting or uploading the `.fbx`:
   - Silhouette & proportions read clearly at gameplay distance.
   - Zero floating/detached limbs, inside-out normals, pink/missing textures, or crushed geometry.
   - Base/feet rest cleanly on `Z = 0`.
4. Export `.fbx` to `art/blender/exports/` with:
   - `axis_forward='-Z'`, `axis_up='Y'`
   - `apply_unit_scale=True`, `apply_scale_options='FBX_SCALE_ALL'`
   - `path_mode='COPY'`, `embed_textures=True`
   - `use_mesh_modifiers=True`

## 4. Verify & Hand Off
- Confirm `.fbx` exists, polycount/bounding box matches config, and proceed to [`roblox-studio-import.md`](roblox-studio-import.md).
