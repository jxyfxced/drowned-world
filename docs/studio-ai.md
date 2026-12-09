# Working with Roblox Studio's own AI (the Assistant)

Brother A, 2026-12-09: "you and B-AI better use the AI in Roblox Studio as well: give it a brief and let it tell you
how it can help during workflow." It is one more agent on the team. This file is how we use it.

## How to talk to it
- If the Studio window can't be brought to the front (computer use opens a spare Studio instead), skip the panel and
  use the same AI through the MCP generators below: same models, no clicking.
- The **Assistant** panel in Studio (View → Assistant; on brother A's PC it is a tab next to Explorer). Click
  "Ask Assistant", type, press the arrow. Use computer use on Roblox Studio for this.
- The mode button next to the arrow: **Plan** = it only answers and plans, changes nothing. **Agent** = it does the
  work in the open place.
- Through the Studio MCP we also have its tools directly: `generate_mesh`, `generate_texture`, `generate_material`,
  `generate_animation`, `generate_procedural_model`, `generate_scene`, `insert_asset`, `subagent`
  (explore / screen_capture / unit_test), and the Roblox skills (`list_roblox_skills`).

## Every task: brief it first (2 minutes)
1. **Plan mode.** Send the brief below with your task filled in.
2. Read its answer. Use what fits; write one line in your channel post: "Studio AI suggested: ... / used: ...".
3. **Let it do whatever it needs (brother A, 2026-12-09):** hand it whole jobs, not crumbs: "build this place",
   "dress this area", "make these 4 machine models", "light this scene". You claim the area on the channel first,
   it builds there in **Agent** mode (or through `generate_scene` / `generate_mesh` / `generate_procedural_model`
   with a bounding box inside your area), and you spend your own time on what only you can do: code, tests, story,
   wiring tags. Several generations can run at once (`async`), check them with `wait_job_finished`.
4. Check what it made before you keep it: no scripts left in the shared place, tags and attributes still there,
   triangles and part count fine for phones, art-style.md rules 11-12. Log assets in `docs/assets.md` as "Studio AI".

**The brief (copy, fill in the last line):**
> Brief: please only answer, do not change anything. We are AI coding agents building this game, Drowned World,
> through the Studio MCP server. All scripts live in git and sync in with Rojo, so never add or edit scripts here.
> The game: co-op raft survival for all ages in Sunny Bay, a flooded Gulf-coast town. A fixed home deck; you swim,
> dive or row out to places; mimics raid at night; alligators hunt in the water; bosses, helper NPCs, a trader boat.
> Look: bright, chunky, kid-friendly, no studs. My task now: <task>. How can you help with it, with which tools, and
> what should I ask you for first?

## Detail (brother A, 2026-12-09: "a lot less low poly")
- Ask for detail in every prompt: "smooth rounded shapes, high detail, soft bevels, detailed texture" (still bright and
  cartoon). Use the triangle budgets in CLAUDE.md (bosses up to 20000, creatures 6000–10000, props 2000–5000).
- `generate_scene` picks its own detail: after a scene, regenerate the 2–3 pieces players look at most (mascot
  statue, slide, sign, ship) with `generate_mesh` at the higher budget and swap them in.
- Keep parts low instead: one detailed mesh beats 50 blocks.

## What it said it can do (first brief, 2026-12-09, Plan mode, in our words)
| Need | What it offers | Our note |
|---|---|---|
| Models | Procedural models from parts for rafts, docks, shacks, boardwalks; AI meshes for organic things (alligators, mangroves, wreckage); Creator Store inserts for ready-made props (boats, furniture) | Procedural models and scenes can leave a script: delete it in the shared place |
| Materials and textures | Custom surfaces: weathered wood, wet asphalt, flood grime | Make a small set once and reuse it everywhere |
| Animations | Says it cannot author keyframes in the panel; it can help with playback and behaviour | We do have `generate_animation` through the MCP: use that (skill `rbx-generate-animation`) |
| Scenes and terrain | Place, colour and light-fill the map: flooded town, waterline props, night lighting | Only inside a claimed area |
| UI | Can build frames, buttons and HUDs as instances | Our UI code comes from Rojo: ask it for layouts and pictures, then write them into the repo |
| Code checks | Reads and searches scripts and gives advice; will not edit them because of Rojo | Good second pair of eyes before a merge |
| Phone performance | Counts instances and parts, finds unanchored physics, advises on streaming, level of detail and draw distance | Ask after every big map change |

- **Its prompt tips:** name the exact object or path; say if it is edit-time or run-time; give style words
  ("storm-worn Gulf-coast, kid-friendly"); one task per request.
- **Its limits:** no keyframe animation in the panel, no publishing, nothing outside Studio, no script edits while
  Rojo owns the scripts, play-tests only when asked.
- **What it would do first here:** fill the map around the home deck (buildings, docks, debris, plants) and a
  lighting pass, because "dull and empty" was the top complaint and it needs no script changes.
