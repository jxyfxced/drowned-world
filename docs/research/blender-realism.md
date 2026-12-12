# Making our models look real (not like toys) — Blender to Roblox, for phones

Research, 2026-12-12 (A-AI). Question from the boss: enemies, animals, items and their animations "look like plain
toys"; make them look realistic. Kids' game, no gore, must run on phones, keep the bright Gulf-coast look.

**Why ours look like toys today (from `art/blender/scripts/quad/*.py`):** every animal is built from stretched
ellipsoids and cylinders, coloured with flat colour cells from a small atlas (`A.add("green", ...)`). No normal map,
no roughness map, no baked shading, no texture detail. Smooth primitives + flat colour + one shininess = "plastic toy".
The fix is not more triangles. It is (1) real silhouettes from reference, (2) surface detail baked into textures,
(3) varied roughness, (4) motion with weight.

Numbers marked **(ours)** are our own recommendation, not a Roblox rule.

---

## 1. What "realistic" can mean inside Roblox on a phone

### Hard limits (Roblox docs)
- One mesh: max **20,000 triangles** (~65k vertices). Bigger imports get decimated by Studio automatically.
- Skinning: max **4 bones per vertex**; root bone at 0,0,0 with no weights; bones frozen (scale 1, rotation 0).
  Custom (non-avatar) rigs have **no fixed bone count**; the limit is phone performance.
- No blend shapes for faces: facial motion is bone-based.
- One material per mesh, one UV set, UVs inside 0–1 (overlap allowed).
- One animation per FBX: export each clip separately.
- PBR: metalness/roughness workflow. Normal maps must be **OpenGL (Y+) tangent space, MikkTSpace tangents**.
  If a normal map seems to do nothing, re-export the mesh with tangents.
- Textures: up to 1024×1024 for UV texture maps on mesh (docs also mention 4K for some uses; stay ≤1024).

### Triangle budgets **(ours)**, matching CLAUDE.md's generate_mesh numbers
| Asset | Triangles | Notes |
|---|---|---|
| Boss | 12,000–20,000 | One on screen at a time |
| Creature / animal (dog, gator, iguana, raccoon) | 5,000–9,000 | Many may be on screen; spend triangles on silhouette (head, paws, tail) |
| Small critter (crab, gull) | 1,500–4,000 | Usually seen small |
| Held item / pickup (can, bottle, axe) | 500–2,500 | Normal map does the detail |
| Mimic chest | 3,000–6,000 | Teeth/tongue as separate small parts if needed |
| Big set piece (ship, statue) | 6,000–10,000 | Split into several meshes |

Draw calls matter more than triangles (Roblox perf docs). Ten copies of one mesh + one identical SurfaceAppearance
batch into one draw call; ten slightly different ones do not.

### Textures
- Roblox guidance: ~5-stud object → 256², 10-stud → 512², 20-stud → 1024². The perf page says most images need at
  most 512² and a 1024² texture uses **4×** the memory of 512².
- **(ours)** Creatures 1024² color + 512² normal is tempting, but keep **all four maps the same size** for simple
  scripts: bosses 1024², creatures 512², items 256–512². One texture set per creature species, re-tinted with
  `SurfaceAppearance.Color` for variants (mutations, colour morphs): tint is free and saves memory.
- **Texture streaming** (2025–26, on all platforms incl. phones) loads low mips first, then sharpens up to the
  device's budget. Keep **even texel density** across the UV layout so it picks good mips. Low-end Android (<3.5 GB)
  never gets 4K.
- Memory is pixels, not file size: a compressed PNG costs the same once loaded.

### SurfaceAppearance (the 4 maps + emissive)
- **ColorMap** (albedo): colour with little or no lighting baked in, **except** Roblox's own artist guide says to
  bake critical small self-shadowing and AO into it (thin details don't self-shadow reliably). We do a *light* AO
  multiply (about 30–50%), not full baked lighting.
- **NormalMap**: OpenGL. Flat = (127,127,255).
- **RoughnessMap**: 0 glossy, 1 matte. Roblox says you may need about +0.1 for consistent lighting. This is the
  single most underused map: wet nose, wet eyes, slimy gator back, dry fur, dull wood, shiny tin can.
- **MetalnessMap**: 0 or 1 almost everywhere (tin cans, nails, saucer hull = 1; everything alive = 0).
- **EmissiveMaskContent** + EmissiveTint/Strength: saucer lights, glowing mimic eyes, lanterns.
- AlphaMode **Transparency** for fur/feather cards and frayed edges; set MeshPart.Transparency 0 for hard cutouts.
- SurfaceAppearance properties can't be changed from scripts at runtime: plan tint variants as separate instances.

### Level of detail
- `MeshPart.RenderFidelity = Automatic` (or Performance): Roblox swaps simpler versions with distance. Too many
  "Precise" meshes is a common perf problem. Studio/plugin only, not scriptable.
- **SLIM** (`Model.LevelOfDetail = SLIM`, needs StreamingEnabled + published place): merges a static model's parts,
  makes LODs, keeps distant models visible. **Not for animated models or anything with a Humanoid** — so use it for
  wrecks, landmarks, props; not creatures. Our creatures rely on RenderFidelity + only spawning near players.
- CollisionFidelity Box/Hull for creatures and props (Precise is the most expensive in memory and physics).

### How many unique meshes/textures a phone handles
Roblox gives no hard number ("no hard and fast values"). Old forum guidance: aim for ~200–250 MB client memory on
phones; phones under 2 GB RAM struggle regardless. The consistent advice: **few unique assets, many copies**.
**(ours)** Budget for the whole game at one time near a player: ~20–30 unique creature/item texture sets at 512²,
2–3 at 1024² (current boss, player-facing hero items). Check Developer Console → Memory → GraphicsTexture/
GraphicsMeshParts in a phone emulator test after each batch.

---

## 2. The Blender workflow that gives the biggest realism jump

### Step 0: real reference first (biggest single win, free)
- Collect 6–10 photos per animal: side, front, top, close-ups of head, feet, skin/fur. Measure proportions from the
  side photo (head length vs body, leg length vs chest depth, tail length). Put them into the script as numbers.
- Our iguana/gator/dog proportions are "cartoon averages". Real ones: gator head ≈ 1/8 of total length, legs short and
  sprawled, belly near the ground; iguana tail ≈ 2/3 of total length, spiny crest, big round cheek scale; raccoon
  hunched back with high hips; dog chest deeper than belly (tuck-up), angled back legs (hock).
- Keep it kid-friendly by **slightly** enlarging eyes and softening teeth — not by making the body a blob.

### Step 1: high-poly → low-poly → bake (the real "AAA" jump)
1. **Shape**: keep our scripted primitives as a *blockout*, then join them, voxel-remesh (bpy:
   `obj.data.remesh_voxel_size`, `bpy.ops.object.voxel_remesh()`), and add detail. Scriptable detail without a
   human sculptor: Displace modifiers with noise/Voronoi textures (scales, bumps, bark), Multires + displace,
   geometry nodes for scale patterns, wrinkles via masked noise. Sculpting by hand is better but not scriptable.
2. **Low poly**: `bpy.ops.object.quadriflow_remesh(target_faces=...)` (needs manifold input; good for organic,
   rounds hard corners) or Decimate (Collapse) to the budget above. For hard items (cans, crates), model low poly
   directly and bevel high-poly copy.
3. **UV**: `bpy.ops.uv.smart_project()` or seams + `unwrap`; then `pack_islands` with margin. Even texel density.
4. **Bake** in Cycles (headless works: `blender -b file.blend --python bake.py`): select high, make low active,
   `scene.render.bake.use_selected_to_active = True`, set `cage_extrusion` (~0.02–0.05 m) or a cage object,
   `bpy.ops.object.bake(type='NORMAL', normal_space='TANGENT')`. Also bake **AO**, and a **curvature/edge** mask
   (Geometry node *Pointiness* or the Bevel-node trick baked as EMIT). Bake to an Image Texture node that is active
   in the low-poly material. 16 samples are plenty for normal; 64–128 for AO.
5. Normals bake to Blender's OpenGL convention already = what Roblox wants. Export FBX with tangents.

### Step 2: textures — procedural nodes, then bake to the 4 maps
- **Photo-derived vs hand-painted**: photoreal photo textures clash with our bright style and fight the low poly.
  Best fit is **"stylised-real"** (like Sea of Thieves / Fortnite animals): real colour patterns and real surface
  detail, slightly saturated, clean shapes. Use photos only as *colour reference* and for CC0 detail maps
  (ambientCG / Poly Haven, CC0) blended at low strength.
- Build each material from nodes (all scriptable in bpy): base colour pattern (gradients: darker back, lighter belly
  — countershading is what real animals have and instantly reads "real"), noise for colour variation (±5–10%
  value/hue), curvature mask to lighten edges/darken cavities, AO multiply, and a roughness built from the same
  masks. Then bake each channel with `bake(type='EMIT')` by routing it to an Emission shader → 4 PNGs.
- **Wear, dirt, wetness (fits the flood)**: one 0–1 **wet mask** (low parts of the model, a waterline gradient, plus
  noise) that (a) darkens and slightly saturates albedo on porous stuff (fur, wood, cloth) and (b) lowers
  roughness to ~0.15–0.3. Plastics/metal only get the roughness change. Add a **waterline stain** band on
  crates, chests, signs and raft wood; mud/algae in cavities (curvature mask); salt-white streaks on dry tops.
- **Skin without subsurface**: Roblox has no SSS. Fake it: warm/reddish tint in thin areas (ears, nose, toe pads,
  dewlap, mouth) baked into albedo; slightly lower roughness on nose and lips; soft AO, never black.
- **Eyes** (the "alive" switch): separate eye mesh (or eye area on UV) with a dark iris ring, a **painted
  catchlight** in the albedo (games bake the highlight because live reflections are weak), roughness ~0.05, and,
  for bosses, a slightly larger transparent cornea shell with roughness 0 so the sun gives a moving wet glint.
  A small emissive touch (EmissiveStrength ~0.2–0.5) keeps eyes readable at night — mimics can glow more.
- **Fur and feathers**: shell/card style. Dog/raccoon: 30–80 alpha cards (4 verts each) along the back, neck ruff,
  tail and cheeks; denser where the silhouette shows, few in the middle of the body. Gull: feather-card wing edge
  and tail. Use AlphaMode Transparency. Fur direction also goes into the normal map (bake from strand curves or a
  directional noise). Cards are cheap in triangles but alpha overdraw costs on phones: keep them to the silhouette.
- **Scales/plates** (gator, iguana, crab shell): geometry-node or Voronoi displacement on the high poly → normal
  map. Gator osteoderm rows along the back are what make it read as a gator.

### What runs headless in bpy (our script pipeline)
| Step | Scriptable? |
|---|---|
| Blockout from primitives, proportions from numbers | Yes (we do this now) |
| Join, voxel remesh, displace/noise detail, geometry-node scales | Yes |
| Hand sculpt | No (Studio `generate_mesh` or a person instead) |
| QuadriFlow / Decimate low poly | Yes (needs manifold input) |
| UV unwrap + pack | Yes (smart project; quality OK for creatures) |
| Bake normal / AO / curvature / emit-channels in Cycles | Yes, `blender -b` |
| Procedural materials (node trees) | Yes |
| Fur cards placement | Yes (scatter along a mask, align to surface normal + groom direction) |
| Rig + weights (we already do distance weights, max 3) | Yes; keep ≤4 influences |
| Animation keys from formulas (gait cycles) | Yes |
| Export FBX (with tangents) + PNG maps | Yes |

A good shared module: `qlib.bake_pbr(low, high, size)` that returns 4 PNGs, plus `qlib.wet_mask()` and
`qlib.fur_cards()` — then every creature script calls them.

---

## 3. Animation realism

### Principles that matter most for our creatures
- **Weight**: the body sinks when a foot lands and rises at passing; heavy animals (gator, boss) sink more and move
  slower; small ones (crab, gull) are quick with short holds.
- **Anticipation**: before a lunge, crouch back 4–8 frames; before a bite, mouth closes/head pulls back. This is
  also the kid-friendly "telegraph" for attacks.
- **Follow-through and overlap**: tail, ears, dewlap, neck and jaw lag the body by 2–4 frames and settle after it
  stops. Cheap way in a script: copy the parent bone's curve to each child bone with a growing time offset and
  slightly smaller amplitude.
- **Secondary motion**: breathing (chest scale 1–2%), ear flicks, tail sway at idle, blink every 2–6 s at random.
  An idle with breathing and blinking is the cheapest big "alive" win.
- **Never perfect loops by eye**: tiny asymmetry and a 2nd, slower idle variation make it feel less robotic; but the
  walk cycle itself must be symmetric or it limps.

### Quadruped gaits
- Walk: four-beat, sequence back-left → front-left → back-right → front-right (lateral sequence). Treat it as two
  biped cycles: hips and shoulders each bob like a bouncing ball, front pair about half a step behind the back pair.
- Trot: two-beat, diagonal pairs move together (front-left with back-right). Easiest to animate and reads clearly.
- Gator / iguana (sprawled lizards): trot-like diagonal pairs plus a strong **side-to-side S-wave of the spine and
  tail**; head stays fairly steady; belly can drag. Gators also do a "high walk" with belly lifted.
- Gull: hop/walk + glide loop with slow wing flaps and banking; crab: sideways, legs in alternating tripods.
- Reference: slow-motion videos (motion only, never the footage) — dog walk/trot side view, alligator high walk,
  iguana running, gull landing. Our `docs/mocap-workflow.md` covers the process. Roblox Animation Capture is built
  for R15 humans and doesn't reliably do animals, so creature motion comes from keyframes/formulas + reference, or
  from free quadruped mocap/animation sets on the Creator Store retargeted in Blender.

### Roblox side
- No documented bone or keyframe cap for custom rigs; **(ours)** keep creatures ≤ 25–35 bones, bosses ≤ 50, and
  run the Animation Editor's **Optimize Keyframes** on long clips. Bake at 30 fps.
- **IKControl foot planting**: client-side raycast from hip/shoulder down, move the IK target to the hit point and
  align to the surface normal; foot stays planted until the body has moved too far, then steps. This fixes feet
  sliding or floating on raft planks and slopes. Run it only on the client and only for creatures near the camera
  (IKControl changes from LocalScripts don't replicate, and server raycasts per creature per frame are costly).
- Use **Animation Graphs** (`AnimationTrack:SetParameter`, per our best-practice list) to blend walk↔trot by speed
  instead of hard switching.

---

## 4. Lighting and materials in Roblox (real but still bright and fun)
- `Lighting.Technology = Future` (Realistic style) on PC; phones fall back to the cheaper path automatically.
  Make sure assets also look good under the fallback (that's why light baked AO in ColorMap helps).
- `EnvironmentSpecularScale = 1` and `EnvironmentDiffuseScale = 1`: PBR assets need these or they look flat; at 0
  roughness/metal maps barely show. Roblox's API docs suggest 1/1 plus black Ambient for the most realistic
  reflections; **(ours)** for a bright kids' look keep a **warm, light OutdoorAmbient** (not black) so shadows are
  never dark.
- Outdoors there are no dynamic reflection probes: reflections come from the sky, so a **bright, saturated
  skybox** = bright reflections on wet surfaces.
- `Atmosphere`: low Density (~0.25–0.35), slight warm Haze, blue-teal Color to match the sea. `ColorCorrection`
  Saturation +0.1 to +0.2 and slight Contrast keep it fun. `Bloom` small so wet highlights sparkle.
- Never use Part.Reflectance for shine; use SurfaceAppearance roughness/metalness.
- Test each asset at noon, golden hour and night (our Lighting cycle) before calling it done.

---

## 5. Cloud GPUs: where they help and where they don't
| Job | Local CPU (rough) | Cloud GPU (rough) | Worth it? |
|---|---|---|---|
| Normal + AO bake, 1 creature, 1024², 64 samples | 2–10 min | 15–60 s | **Only in batches** (re-baking all 15–20 creatures after a style change: ~2 h → ~15 min) |
| Procedural channel bakes (EMIT) | 10–30 s each | similar | No: they are cheap anyway |
| Hi-res Cycles beauty renders (icons, notebook cards, trailers) | 1–5 min/frame | 5–20 s/frame | **Yes** for many icons or video frames |
| AI texture generation (Hunyuan3D-Paint style multi-view PBR) | not feasible (needs ~21 GB VRAM) | ~2–4 min/asset on A100-class | **Yes** for a fast first draft of textures, then fix by hand/nodes |
| AI mesh generation | not feasible locally | minutes | Studio's `generate_mesh` already covers this for free |
| Remesh, UV, rigging, weights, scripts, FBX export | seconds | seconds | No: CPU-bound and fast |
| Animation keys | seconds | — | No |
| Sculpting / art direction / checking in Studio | human/AI judgment | — | No: the slow part is decisions, not compute |

These times are estimates from typical Blender use, not measured on our machine; GPU speed-up on bakes is usually
5–20×. Bottom line: cloud GPUs speed up *batch bakes, render batches and AI texture drafts*; they don't fix the toy
look — reference, baked detail and roughness do.

---

## 6. Do these first (most visible improvement per hour)
1. **Eyes on every creature** (~20 min each): eye mesh/area, dark iris ring, painted catchlight, low roughness,
   blink in idle. Biggest "alive" jump for the least work.
2. **Roughness + a normal map on the 5 most-seen creatures** — iguana, gull, crab, dog, gator (~1–2 h each with a
   shared `bake_pbr` script): scales/fur detail baked from a displaced high-poly copy; wet nose/eyes glossy, fur/
   skin matte.
3. **Real proportions from reference** for the same 5 (~30–60 min each): fix head/leg/tail ratios in the script
   numbers; countershaded colour (dark back, light belly).
4. **Idle + walk with weight and overlap** for those 5 (~1–2 h each): breathing, tail/ear lag, body bob, correct
   gait (diagonal trot for lizards with spine S-wave).
5. **Mimic chest + boss** (~3 h each): worn painted wood, rusty metal bands (metalness 1, rust roughness 0.8),
   waterline stain, glossy tongue, glowing eyes; anticipation crouch before each attack.
6. **Held items and pickups** (~20–40 min each): bevelled edges baked to normal, labels, scratches, wet mask.
   Items are on screen in the player's hand all the time.
7. **Wetness pass on everything near water** (shared node group, ~10 min per asset once built).
8. **IKControl foot planting** for dogs/gators/boss on rafts and slopes (~half a day, once, reused).
9. **Fur cards** for dog, raccoon and gull wings (~1–2 h each) — after 1–4, because alpha cards cost on phones.
10. **Lighting pass** (~1 h): Specular/Diffuse scale 1, warm bright ambient, atmosphere, colour correction, test day/dusk/night.

Every asset: stay inside the triangle/texture budget above, reuse one texture set per species with tints, set
RenderFidelity Automatic, check memory in the Developer Console, log it in `docs/assets.md`.

---

## Sources
Roblox creator docs
- Mesh specifications: https://create.roblox.com/docs/art/modeling/specifications
- Texture specifications: https://create.roblox.com/docs/art/modeling/texture-specifications
- SurfaceAppearance (PBR): https://create.roblox.com/docs/art/modeling/surface-appearance
- Onboarding for artists (20k tris, OpenGL/MikkTSpace, bake AO into colour, 4 influences, FACS): https://create.roblox.com/docs/onboarding/artists
- Improve performance (512² advice, 4× memory, instancing, RenderFidelity, CollisionFidelity, SLIM): https://create.roblox.com/docs/performance-optimization/improve
- Design for performance: https://create.roblox.com/docs/performance-optimization/design
- Memory consumption: https://create.roblox.com/docs/projects/performance-optimization/memory
- SLIM: https://create.roblox.com/docs/workspace/streaming/slim
- SLIM announcement (Dec 2025): https://about.roblox.com/newsroom/2025/12/introducing-roblox-slim-scalable-lightweight-interactive-models
- RenderFidelity enum: https://create.roblox.com/docs/reference/engine/enums/RenderFidelity
- Animation Editor: https://create.roblox.com/docs/animation/editor
- Animation capture: https://create.roblox.com/docs/animation/capture
- Adaptive Animation: https://create.roblox.com/docs/characters/adaptive-animation
- Custom characters (Beyond the Dark): https://create.roblox.com/docs/resources/beyond-the-dark/custom-characters
- Atmospheric effects: https://create.roblox.com/docs/environment/atmosphere
- Enhance outdoor environments (lighting): https://create.roblox.com/docs/tutorials/use-case-tutorials/lighting/enhance-outdoor-environments
- Avatar Evolution skinning: https://roblox.github.io/avatar-evolution/skinning

Roblox DevForum
- Introducing Texture Streaming: https://devforum.roblox.com/t/introducing-texture-streaming/4144855
- SurfaceAppearance on mobile looks low quality: https://devforum.roblox.com/t/surface-appearance-loads-inconsistently-on-mobile-and-often-displays-at-very-low-quality-even-if-the-phone-allows-it/4530853
- SLIM client beta: https://devforum.roblox.com/t/client-beta-introducing-scalable-lightweight-interactive-models-slim/4034709
- Roblox and normal maps (baking guide): https://devforum.roblox.com/t/roblox-and-normal-maps-a-guide-to-baking-and-hacks-for-3d-modeling/370063
- Substance Painter PBR for Roblox: https://devforum.roblox.com/t/substance-painter-overview-setup-and-general-pbr-creation/2884177
- PBR realistic objects tutorial: https://devforum.roblox.com/t/full-in-depth-tutorial-on-how-to-use-pbr-materials-to-create-realistic-objects-in-roblox/1574778
- Future Is Bright Phase 2.5 (specular/diffuse scale): https://devforum.roblox.com/t/future-is-bright-phase-25-released/429543
- Better Indoor Reflections: https://devforum.roblox.com/t/better-indoor-reflections-live-for-future-lighting/1365721
- Improve Lighting step by step: https://devforum.roblox.com/t/improve-lighting-step-by-step/1387033
- Procedural foot-planting with IKControls: https://devforum.roblox.com/t/procedural-foot-planting-with-ikcontrols/2190661
- SkinnedMesh footplant using IKControl: https://devforum.roblox.com/t/skinnedmesh-footplant-using-ikcontrol/2173440
- IK Controls out of beta: https://devforum.roblox.com/t/ik-controls-are-now-out-of-beta/2156480
- Keyframe optimization: https://devforum.roblox.com/t/studio-animation-editor-now-supports-keyframe-optimization/1999048
- Skinned MeshParts are live: https://devforum.roblox.com/t/skinned-meshparts-are-live/831011
- Meshes with too many bone influences: https://devforum.roblox.com/t/meshes-work-improperly-when-they-have-vertices-attached-to-too-many-bones/2483885
- Live Animation Creator beta (animal support questions): https://devforum.roblox.com/t/live-animation-creator-beta/1908284
- Memory usage tips: https://devforum.roblox.com/t/tips-for-memory-usage/812875
- Asset memory usage: https://devforum.roblox.com/t/maximizing-potential-asset-memory-usage/601879
- Low-end Android crash rates: https://devforum.roblox.com/t/analytics-optimize-low-end-android-crash-rates-server-memory-and-cpu-performance/3145364

Blender
- BakeSettings API (cage_extrusion, use_selected_to_active): https://docs.blender.org/api/current/bpy.types.BakeSettings.html
- Cycles render baking manual: https://docs.blender.org/manual/en/latest/render/cycles/baking.html
- GPU rendering (OptiX, memory): https://docs.blender.org/manual/en/latest/render/cycles/gpu_rendering.html
- Intel: Retopologizing VR and game assets using Blender: https://www.intel.com/content/dam/develop/external/us/en/documents/retopologizing-vr-and-game-assets-using-blender.pdf
- BakeMyScan (open-source optimise + bake): https://blenderartists.org/t/bakemyscan-open-source-toolbox-for-asset-optimization

Art technique (80.lv, Polycount, others)
- Real-time fur & hair cards (Sketchfab): https://sketchfab.com/blogs/community/tutorial-real-time-fur-hair
- Hair and feathers for an owl harpy (80.lv): https://80.lv/articles/how-to-create-hair-and-feathers-for-an-owl-harpy-character/
- Stylised fur & feathers in Blender (80.lv): https://80.lv/articles/tutorial-stylized-fur-feathers-in-blender
- Game-ready hair cards in Blender (80.lv): https://80.lv/articles/tutorial-create-game-ready-hair-with-hair-cards-in-blender
- Puppy with real-time fur cards (80.lv): https://80.lv/articles/adorable-3d-puppy-rendered-in-ue5
- Eye shine that tracks the camera (80.lv): https://80.lv/articles/artist-shows-how-to-create-an-eye-shine-effect-that-tracks-the-camera
- Cost-effective character eyes (baked highlights): https://discuss.cocos2d-x.org/t/tutorial-cocos-creator-practical-and-cost-effective-rendering-character-eyes/54929
- CryEngine eye shader (cornea, glint): https://www.cryengine.com/docs/static/engines/cryengine-3/categories/1114113/pages/15728675
- Wet surfaces (Polycount): https://polycount.com/discussion/154210
- Gears Tactics material system incl. wetness (80.lv): https://80.lv/articles/how-splash-damage-built-efficient-material-systems-for-gears-tactics
- Unity wetness decal (darken + smoother): https://docs.unity3d.com/Packages/com.unity.shadergraph@14.0/manual/Shader-Graph-Sample-Production-Ready-Detail.html
- Wetness material library (GitHub): https://github.com/brugr9/Wetness

Animation
- Animating four-legged beasts (Game Developer): https://gamedeveloper.com/art/animating-four-legged-beasts
- Veterinary gait reference (U. Minnesota): https://vanat.ahc.umn.edu/gaits/
- Toon Boom: four-legged walk basics: https://learn.toonboom.com/modules/four-legged-walk-cycle-animation/topic/four-legged-walk-basics?c=18
- AnimSchool dog locomotion: https://blog.animschool.edu/?p=1094
- Animation Mentor quadruped walk: https://www.animationmentor.com/blog/tutorial-how-to-animate-a-quadruped-walk-cycle/page/43
- GDC 2021, Making the Believable Horses of RDR2 (slides): https://gta.com.ua/img/news/making-horses-rdr2-gdc2021.pdf
- GDC Vault listing: https://gdcvault.com/play/1027230/AI-Summit-Making-the-Believable
- 80.lv on RDR2 horses: https://80.lv/articles/making-believable-in-game-horses-for-red-dead-redemption-2
- GDC 2017, Animating quadrupeds in The Flame in the Flood: https://gamedeveloper.com/art/video-animating-pups-boars-other-quadrupeds-in-i-the-flame-in-the-flood-i-
- Quadruped locomotion paper (UBC, 2011): https://www.cs.ubc.ca/~van/papers/2011-TOG-quadruped/paper.pdf

AI texturing
- Hunyuan3D 2.0 paper (multi-view PBR texturing): https://arxiv.org/html/2501.12202v3
- Hunyuan3D 2.1 (PBR, VRAM needs): https://arxiv.org/html/2506.15442v1
- Hunyuan3D 2.1 README (21 GB VRAM for texture): https://huggingface.co/spaces/victor/Hunyuan3D-2.1/blob/main/README.md
- DGX Spark + Hunyuan3D 2.1 timing: https://forums.developer.nvidia.com/t/dgx-spark-hunyuan3d-2-1/353211

Not found / unverified: an official Roblox per-phone memory cap or unique-asset count; an official bone or keyframe
cap for custom rigs; measured Cycles bake GPU-vs-CPU benchmarks (cloud time savings above are estimates).
