# Cinematics: how our cutscenes should look

Brother A, 2026-12-09: "for cinematics" + a link to a hit Roblox-style short film (a 12-minute "Ink Game" animation, 24M
views, made in Blender) + "use ForgeGUI, without buying it, just to understand things". What we learned and what we use.
Our cutscenes stay short (5–8 s, 2–3 shots, Skip button, story.md first); this is about making those seconds look good.

## What the film does (frames sampled across the 12 minutes)
1. **Close-ups first.** Many shots are a hand, a face, an object (a fist on a car door, a doll's face, a gun port).
   The camera is close with a narrow field of view; the background is soft and blurred.
2. **Big threat = low camera.** The giant doll is shot from below so it towers; the players are shot from above when
   they are small and in danger (high angle on a platform over a drop).
3. **Over the shoulder.** We see the hero's back/head big in the corner and the thing he looks at behind (huge pillars).
   You feel you are there.
4. **One thing to look at.** Each frame has one clear subject in the middle or on a third line; everything else is
   darker or blurred.
5. **Light tells the mood.** Warm sunset outside, cold teal inside; strong rim light on heads; haze/fog in the air.
6. **Captions centred at the bottom, white with a dark edge,** short lines, over the picture (not in a box).
7. **Crowds read as a group:** same costume colour, the hero in the middle, moving the other way or facing the camera.

## What ForgeGUI is (looked only, no account, nothing bought)
An AI website for game creators: makes 2D game art, GUI pictures, thumbnails and 3D props from a prompt (Roblox style
filter), a community library of free/commercial assets, and a Studio plugin ("ForgeMCP"). Making anything needs a
sign-in and uses credits. Its GUI output is a picture, not a working ScreenGui. For us it shows: **cinematic
thumbnails and UI art are made from one clear prompt with a style reference.** We do the same with Studio's own AI
(`generate_texture`/`generate_mesh`) and our art-style.md, so we don't need it. A brother can try it later (sign-in).

## Our rules (use for every cutscene; code: `src/shared/Cutscenes.luau`)
- **3 shots, a real shot list:** (1) wide "where are we" (high, slow push in), (2) close-up on the who/what
  (narrow FOV 30–40, blurred background, low angle if it is a threat), (3) over-the-shoulder of the crew looking at it,
  with the caption that says what to do.
- **Move a little, never spin:** slow push-in or slide (5–15 studs per shot), ease in-out; a quick cut between shots;
  a short fade through black only at the start and end.
- **Focus:** depth of field on during cutscenes, focus on the subject; off again after.
- **Mood light per scene:** a ColorCorrection tint for the shot (warm day, orange dusk, teal night/underwater, red
  for a boss), back to normal after. Stay bright and kid-friendly (art-style.md), never grey.
- **Characters act:** the subject plays an animation in the shot (boss roar, helper waving, gull flapping): one
  `generate_animation` clip per hero moment.
- **Small shake only for impact** (boss slam), 0.3 s.
- Captions: ≤ 8 easy words, centred bottom, the last shot says what to do next.

## Code to add (task "Characters move, cutscenes have angles", A part)
`shot(...)` gets optional fields, old cutscenes keep working:
`Fov` (number, default 70), `Focus` (anchor-space point for DepthOfField; nil = off), `Tint` (Color3 for
ColorCorrection), `Shake` (seconds), `Anim` (name of a model + animation to play), `Cut` ("cut" default / "fade").
Client applies them per shot and restores Lighting and camera afterwards (also on Skip). Then rewrite Boss1,
BossWin1 and the rescue-helper cutscenes to the 3-shot list above.
