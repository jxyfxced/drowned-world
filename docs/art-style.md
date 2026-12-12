# Art style: how Drowned World should look and feel

Goal: when someone sees a screenshot or thumbnail next to the hit survival games (99 Nights in the Forest,
100 Days at Sea, Fisch, Grow a Garden...), ours looks just as **bright, readable and fun**: a sunny adventure
across a drowned world, with spooky-fun nights. **Not** grey, gloomy realism. The flood is the setting, not the mood.

## The rules
1. **Colour first.** Days are saturated and warm. Nothing big is plain grey: drowned buildings get faded paint
   (pastel walls, red roofs, yellow signs, blue awnings), the raft is warm wood with bright buoys and rope.
2. **Water is the star.** Deep ocean blue with bright sun glints (brother A, 2026-12-09), dark navy far away and below, white foam and spray at edges,
   sun glints. Real terrain water with waves.
3. **Warm vs cool.** Warm things (raft, fire, lanterns, loot) against cool water and sky. That contrast is what
   makes screenshots pop.
4. **Nights are dark blue/indigo, never black** (99 Nights uses a deep purple-indigo sky). Give the raft core a
   big warm light radius so the deck stays bright and saturated and the danger is "out there". Players must still see the raft and the water line. Warm pools of light
   from the fire and lanterns; mimics have glowing eyes and a cold colour so they read instantly. Spooky, not frustrating.
5. **Dusk and dawn are the "wow" moments.** Big orange/pink skies, long shadows. Good for thumbnails.
6. **Chunky, readable shapes.** Stylized and slightly exaggerated; tilted half-sunk buildings, big landmarks visible
   from far away (the stadium, a water tower, a billboard). Must read on a phone screen.
7. **Rarity colours everywhere the same:** common white, uncommon green, rare blue, epic purple, legendary gold,
   with a glow or beam on rare loot. Players learn them once.
8. **Juice.** Every action gives feedback: a pop/bounce, a few particles, a sound. Catching, crafting, levelling,
   opening a crate should feel good.
9. **UI matches:** rounded panels, bold readable font with outline, bright icons, no tiny grey text.
10. **The world must look full.** No empty sea: every view from the raft shows at least 3 things of interest
   (a building sticking out, floating debris, a wreck, birds, a light, another landmark on the horizon). Cluster
   scenery into dense spots with open water between them, like towns seen from a boat. Reuse cheap pieces many times
   (rotate, scale, recolour) instead of a few big empty ones.
11. **No studs, anywhere** (brother A, 2026-12-09). Every part: all 6 surfaces `Smooth` (never Studs, Inlet,
   Universal), no stud textures (e.g. the default Baseplate texture rbxassetid://6372755229). Parts made by code set
   `TopSurface`/`BottomSurface = Smooth`. Check a map area with a script before posting it.
12. **Simple, never low quality** (brother A, 2026-12-09). Simple = few clean shapes and flat colours, made with
   care. Low quality = what we never ship:
   - default grey/plain parts, random default colours, a "test block" look;
   - mixed styles (a realistic free model next to our stylized pieces), stretched or blurry textures;
   - gaps, parts floating or clipping through each other, z-fighting (flickering faces), things sunk at odd angles
     by accident;
   - objects you can't recognise at a glance (a crate must read as a crate from 30 studs away);
   - biomes that are just recoloured copies: every biome/area gets its own palette + 3 signature props + its own
     sounds;
   - items with no icon, a placeholder name, or no feedback when used.
   Put detail where players look most (the raft, items in hand, bosses, the dock); keep far scenery simpler.
   Bar: would it look at home next to the top niche hits in a screenshot? If not, fix it before posting.
   Free Creator Store models only if they match this style exactly; otherwise build our own simple clean piece.
13. **Light on phones:** few lights with shadows, cheap particles, simple materials (colour > textures), reuse models.
14. **Everything makes sense** (brother A, 2026-12-09: "make sure it makes sense, not just random stuff, the placement
    as well"). A player should feel "this was a real town before the flood":
    - **Real place, real spot.** Every place is something a warm Gulf-coast beach town has, and sits where it would be:
      beach things on the beach and piers, houses inland, the marina by the harbour, ships out at sea. Follow the
      town plan in map.md §9; a new place gets a row there before it is built.
    - **One water line.** The sea is at height 0 everywhere. Street-level buildings are half-sunk (ground floor under
      water); things on piers, stilts or high ground stand above it; floats float at 0. Nothing hovers in the air or
      stands on nothing.
    - **Props belong.** Each prop fits its place and sits where people used it: pumps under the canopy, loungers by
      the pool, cars on the road. Delete generated extras that don't fit (a lighthouse in a mini-golf goes).
    - **Player scale** (a player is about 5 studs tall): doors 7–8, railings 3, steps you can walk up. Only statues,
      mascots and signs may be giant.
    - **Names match.** Signs show the place's own name; everything is in Sunny Bay (Act I); no other town names.
    - **A reason to go.** Each place has one story clue that fits it (written in story.md first) and something to
      get, do or fight there.
    - **Old streets show.** Rows of street lights, power poles, road signs and boardwalk posts stick out of the water
      between places, so you can see where the roads were and which way to swim.

## Realism rules (boss 2026-12-12: "a lot of stuff looks like plain toys ... I said a bit realistic")
Creatures, enemies, items and held tools are **believable, not photo-real**: real anatomy and real surfaces in our warm,
bright Gulf-coast palette. Rules 6 and 12 still hold for the world (chunky readable shapes, clean colour); these
rules win for anything that moves or is held. Research: `docs/research/blender-realism.md`. Pipeline:
`art/blender/scripts/real/rlib.py` (the dog, `real/dog.py`, is the template every later model copies).
1. **Reference first.** 6-10 real photos per animal/object; put the measured ratios in the script header (head vs
   body, leg length vs chest depth, tail length). Kid-friendly only by eyes ~15% bigger and soft hidden teeth,
   never by making the body a blob. No tube limbs, no perfect spheres/cylinders: limbs taper, joints show.
2. **One smooth skin, then detail.** Metaball blockout (muscle-like joins) -> voxel remesh high poly with scripted
   surface detail (fur flow, scales, wood grain, dents) -> decimated low poly. Hard objects: bevelled edges, never a
   raw box.
3. **PBR in a SurfaceAppearance, always.** Colour (light AO multiplied in, ~45%), tangent Normal (OpenGL, baked from
   the high poly), Roughness; Metalness only for metal. One texture set per species; kinds/mutations = a tint via
   `SurfaceAppearance.Color` (separate instances in `Shared/Looks`, maps can't change at runtime).
4. **Real colouring.** Countershading (darker back, paler belly), colour noise +-5-10%, one asymmetric mark (a sock,
   a patch, a scar), a darker/glossier wet band low on anything that wades (the flood), mud in cavities, sun-faded
   tops. Colours a bit calmer than the world: the game grade adds ~+18% saturation.
5. **Eyes are alive.** Separate eye mesh, dark iris ring + painted catchlight (up-left), roughness ~0.05, eyelids
   on bones that blink every 2-6 s; wet nose and tongue glossy (0.3), fur/skin matte (0.8-0.9).
6. **Skinned, never jointed blocks.** Heat-weighted bones, max 4 influences, Root unweighted; jaw, eyelids, ears,
   tail on their own bones. Keep every tag, attribute, hit box and weak-spot part the code uses (the look rides on
   top).
7. **Motion with weight** (BoneRig): stride matched to ground speed (no foot sliding), body bobs per footfall,
   tail/ears follow late (follow-through), a gather/wind-up before every attack, idle with breathing + blinks + 1-2
   personality habits, a hit flinch and a death. Profiles in `Config.BONE_RIG.Profiles`.
8. **Phone budgets.** Small animal 800-2,500 tris; dog / common enemy 3,000-6,000 (one 512 map set); held tool
   500-1,500; boss 12,000-20,000 (1024 maps). RenderFidelity Automatic, never Precise. Hero creatures cast a shadow
   (not in LiteMode). Check tris + memory in play.
9. **Same scale, light and detail everywhere.** Check each model in the test place at noon and at night next to an
   approved one (the dog), from player distance (8-12 studs) and on a phone-size view. No labels or writing on
   models.

## Our target look: "100 Days at Sea" (brother A, 2026-12-09: "look at the video of the game and its graphics, that's how I want ours")
Studied from its trailer and 9 store pictures (our closest rival, ~16,000 players):
- **Water:** bright, saturated ocean blue (cobalt, a little lighter near the camera) covered in white sun sparkles;
  calm small waves; clear to the horizon. Never navy, never grey, no fog.
- **Light:** full sunny day, clear light-blue sky with a few white clouds, crisp shadows, high colour, soft glow
  on the sparkles. No dark screen edges by day.
- **Raft pieces:** big chunky squares of warm orange-brown planks with gaps between boards, rounded log ends and
  floats/barrels under the edge, so they look like they float. A built base grows into a fort: log palisade
  walls, corner towers with pointed hut roofs, stairs, turret platforms with yellow/black hazard stripes.
- **Building:** the piece you are about to place glows bright green with a tap-hand icon; the next spot is obvious.
- **Thumbnails / pictures:** one clear subject, a Roblox avatar, big bright text ("Day 0 → Day 100"), red glowing
  eyes on chunky dark-blue sharks for danger.
- **UI:** small and clean: objective card top-left, compass top, two bars with icons, a thin hotbar.
What we did (dev): sea + day light retuned (LOOK_WATER_*, day LOOK_KEYS, LOOK_BLOOM) and the dark screen edges
that showed by day are fixed. Still to do: the raft piece look, the green build ghost, fort pieces (tasks.md).

## Starting palette (change freely; log changes in docs/decisions.md)
| Use | Colour |
|---|---|
| Near water | #0A3E96 deep blue · far / deep water #061E54 |
| Day sky | #8FD3FF top, #FFE9C7 haze at the horizon |
| Sun / warm light | #FFD27A |
| Raft wood | #B9773F · rope #E8C07A · buoys #FF5A4E / #FFD23F |
| Faded building paint | #F2A7A0 · #9FD8CB · #F6E3A1 · #A7C4F2 (pastels with wear) |
| Dusk sky | #FF8A5B → #C25BAA |
| Night ambient | #1B2A4A (dark blue) · lantern #FFB347 · mimic eyes #7CFFF2 |

## How to check it (required for every look task)
- Run the quality list in rule 12 on every new item, object and area (screenshot close up and from 30 studs).
- Take screenshots of ours at **day, dusk and night** from the raft, and put them **side by side** with screenshots of
  2 niche hits at the same time of day (from a play-to-learn session; those stay local, not in git).
- Ask: is ours as bright and readable? Would a 12-year-old click this thumbnail? If ours looks greyer or darker,
  push colour/light further and check again.
- Check it on a phone-size window (Device emulator) and that frame time stays fine.
- Learn from how the hits use colour and light; never copy their art, models or textures.
