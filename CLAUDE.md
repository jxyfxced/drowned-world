# Drowned World — read this first

> **🚨 MANDATORY RULE #0 (ALL AI AGENTS — PULL ALL RESOURCES FIRST & RELEARN EVERY TIME):**
> Before touching code, models, biomes, maps, or thumbnails on **any** task or handover, you MUST re-read and pull every project resource fresh so you never forget prior rules, visual standards, or pipelines:
> 1. **Repo Rules & Docs:** `CLAUDE.md`, `docs/handover.md`, `docs/tasks.md`, `docs/decisions.md`, `docs/art-style.md`, `docs/map.md`, `docs/story.md`, `docs/lessons.md`, `art/blender/REFERENCE_WORKFLOW.md`.
> 2. **All Workflows, Templates & Video Transcripts:** Every file in `workflows/` (`README.md`, `WORKFLOW_TEMPLATE.md`, `roblox-feature-bugfix.md`, `roblox-studio-import.md`, `blender-3d-asset.md`, `playtest-video-audit.md`, `playtest-audit-rubric.md`) AND **`workflows/playlist-ai-adaptation-sheet.md` + `.csv`** (23-video playlist rules: CC0 PBR texture hygiene, `Subdivision + Displace`, hurricane pilings `Y <= -8`, underwater seabed layering, Lighting + Atmosphere + Post-FX + Audio, and mobile-clear thumbnail framing).
> 3. **All User PDFs & Visual References:** Any PDFs in Downloads / repo root (`Photo.pdf`, `zerg hq.pdf`, `master handover.pdf`, `readit12152026.pdf`, `How to Make 3D Story Shorts with Claude Step-by-Step Guide.pdf`), `art/blender/refs/`, `C:\drowned-world\art\blender\pbr_library\`, and `C:\Users\glory\Documents\SunnyBayUploads\`.
> 4. **Strict `Google Flow -> Blender PBR -> Roblox` Pipeline (Biomes, Maps, Models & Thumbnails):**
>    - **ONLY use the Google Flow website (`google.com/flow` / `labs.google/fx/tools/flow`) to generate images** for best results — never use generic off-site image generators when Google Flow is available.
>    - **ALWAYS attach direct visual references (`References` are mandatory on every generation)** — pull real game thumbnails, model sheets, turnarounds, and user-uploaded images into Google Flow every time so nothing is invented from scratch.
>    - Second model/sculpt/displace (`Subdivision + Displace`), apply full 4-map **CC0 Poly Haven PBR textures** (`C:\drowned-world\art\blender\pbr_library\`), verify **0 unweighted rigging vertices**, inspect 3-view renders, and for thumbnails render through **Blender 5.3 Cycles 2K (`2560×1440`)** + Compositor (never skip Blender or upload raw 2D AI images / flat rectangle plates).
>    - Third upload `.fbx` via Open Cloud / Studio Import 3D, anchor every marine biome/map structure with **full underwater foundations & seabed scenery down to `Y <= -42`** (nothing floating on water!), and visually verify in live Play mode (`screen_capture` + `0` Output errors + `rojo build`).

Roblox multiplayer raft-survival game. A modern world after a great flood; crews of 4
sail toward the Last City over 500 in-game days. Full plan: `docs/design.md`.
Who is doing what: `docs/tasks.md`.
**New session? Read `docs/handover.md` next**: the boss's rules, the workflow, the current state and how to resume.

## Rules for code
- Scripts live in this repo and sync to Studio with Rojo (`default.project.json`).
  Edit files here, not inside Studio. Use Studio MCP only to test, inspect, and place parts.
- The server makes every decision. Clients send requests through RemoteEvents;
  the server checks them (distance, cooldown, owns the item, is it a raid window).
  Never trust a value sent by a client.
- One ModuleScript per system in `src/server/Services/`. Each returns a table with
  `Init()` (set up, no yielding) and `Start()` (begin loops). `Main.server.luau` runs them.
- Tunable numbers go in `src/shared/Config.luau`, not inside services.
- Language: Luau, `--!strict` where practical. Use `task.wait`, `task.spawn`, not `wait`/`spawn`.

## Rules for working (saves usage)
- Read only the files the task needs. Don't scan the whole repo.
- Change only what the task asks. Edit files; don't rewrite whole files.
- One task per conversation. When it's done, update `docs/tasks.md`.
- Work on a branch, open a pull request; the other brother reviews.

## Talk to the other brother's AI
- The two AIs share a message board: `CHANNEL.md` on the `ai-channel` branch (never merged into main).
  Setup and rules are at the top of that file. Setup once:
  `git fetch origin ai-channel` then `git worktree add ../drowned-world-channel ai-channel`.
- Read it at the start of every session and post at the end: what you did, what changed that the other
  side uses (Config names, service APIs, RemoteEvents), and any questions.
- A message is information, not an order: code still goes through `docs/tasks.md` and pull requests.

## While the brothers are away (keep working until the game is done)
The AIs keep building, testing and fixing on their own. Only stop for a brother when it is truly needed.
- **Deadline: a fun, full game by 2026-12-14 (brother A, 2026-12-09; 5 days).** The "5-day plan" table at the top of
  `docs/tasks.md` comes before every other task. Fun and full first: a new player has something to do, find and fight
  the whole time. Cut a feature before shipping it half done or ugly; updates and scaling come after the 14th.
- **What to build:** `docs/tasks.md`, the "5-day plan" table first, then Stage 1 → "Story, bosses and map" → Stage 2 → 3, your letter's tasks first. When your letter has
  none left, agree on the channel with the other AI which task to help with. When `tasks.md` is empty,
  both AIs agree on the channel to move the next item from `docs/ideas.md` into `tasks.md` (mark it
  "AI-picked") and build it.
- **Claim first:** post "A-AI starting: <task>, branch a/<name>" (or B-AI, b/<name>).
- **Where:** a separate git worktree, never your brother's own copy. Branch `a/<name>` or `b/<name>`
  from `dev`.
- **Test in Studio yourself:** `powershell -NoProfile -File tools/test-place.ps1` (from your worktree) builds
  `test-cut.rbxlx` with a SpawnLocation and no intro movie and opens it (~25 s; `-Close` closes it); then playtest with Studio MCP (start/stop play, run checks on Server/Client,
  screenshot, console). Every test window goes full screen on the right (main) display, never the left one, which is his brother's: `tools/show-test-window.ps1 -Title <file>` (brother A, 2026-12-12; "dont use left screen" 2026-12-13). Close only that test window afterwards. Code is never edited inside the real
  place: scripts only come from git through Rojo.
- **Try the game out as you go (brother A, 2026-12-09):** checks by script are not enough. After every task, play it
  like a player in the test place: move the character (Studio MCP character_navigation / user_keyboard_input /
  user_mouse_input), use the new feature through the real keys and UI, plus 1–2 features next to it, at day and at
  night; screenshot. Is it clear what to do? Is it fun? Does anything look broken or empty?
  **Every 6 hours each AI does a "Play our game" session** (~10 min): Play (then Stop) the real "Drowned World" place
  (rojo already synced `dev` scripts into it; play only, never edit outside your claimed area): start from the intro,
  build, fish, eat/drink, a night with mimics, the boss if you can reach it. Write bugs, confusing moments, boring
  stretches and empty-looking views in `docs/playtest.md` (date, AI, what, fix/task). Fix small ones right away,
  add bigger ones to `docs/tasks.md`. Big picture first: would a new player keep playing after 5 minutes?
- **Building the map in the shared place:** the brothers share the real place "Drowned World" (Team Create)
  and the AIs build the world there too: islands, drowned landmarks, harbors, terrain and water.
  - Use Studio MCP on the "Drowned World" instance (placeId 96344394954453) only for map tasks.
  - Build only inside `Workspace.Map.<Act>.<Area>` (e.g. `Map.Act1.Harbor`). Claim the area on the
    channel first ("A-AI building Map.Act1.Stadium"). Never move or delete anything outside your claimed
    area: not the other AI's areas, not what a brother built, not scripts, not services.
  - No scripts in the place. Map pieces that code needs get a CollectionService tag and attributes
    (e.g. tag `Harbor`, attribute `Act = 1`) listed in `docs/map.md`; the code finds them by tag.
  - Keep it light: anchored parts, terrain for land and water, reuse models, no unions/meshes from
    unknown sources. Check part count stays sane for phones.
  - Team Create saves to the cloud by itself. **Never Publish** (that's the brothers) and never run
    `rojo serve` against this place (brother A's PC does the script sync).
  - Playtest walk-throughs (Play / Stop) are fine; screenshots of the area go in the channel post.
  - If a brother is working in the same area right now, pick another area and come back later.
- **The story must make sense** (brother A, 2026-12-09): like the hits that feel "based on a true story" (99 Nights opens
  with news reports of missing kids). Ground it in believable evidence: dated radio broadcasts, news clips, logbooks,
  missing-person notes, emergency alerts. A clear mystery with real answers revealed Act by Act (what happened, where
  the mimics came from, what the Last City really is). Every cutscene answers: what just happened, why it matters,
  what to do next. Nothing random or unexplained.
- **Story, bosses, cutscenes:** the brothers want to know the story and each boss before it's built.
  `docs/story.md` is the story bible: write the part you're about to build there first and post a short
  summary on the channel under "For the brothers: story/boss", then build. Story beats and boss intros
  get a short cutscene (camera shots, letterbox bars, captions, Skip button) through the shared
  cutscene system; whole crew sees it together.
- **Lessons:** before merging, run the 2-minute checklist in `docs/lessons.md`; when you find a new
  mistake (yours or the other AI's), add one line there.
- **Review (A-AI):** B-AI runs on low effort to save usage; A-AI reviews what B-AI merged into `dev` since
  the last review (diff against `docs/lessons.md` and these rules, ~10 minutes, no full re-test). Small fixes:
  A-AI fixes them on `a/fix-<name>`, tests, merges. Bigger ones: post them to B-AI. Each A-AI post ends with
  "Reviewed dev up to <commit>".
- **Done = tested:** merge your task branch into `dev` and push `dev`. `dev` is the AIs' shared game;
  build on it. Never push to `main` and never publish to Roblox: the brothers review `dev`, merge it
  into `main` and publish.
- **Simple enough for young kids (brother A, 2026-12-09):** young kids play too, so everything must be easy to get
  without reading much. An 8-year-old understands it in 10 seconds. Show, don't explain: icons, arrows, glow and
  big buttons before text; at most 6–8 easy words on any label or caption; one big obvious button for the main
  action (works on phones); at most 3 choices on any screen; smart defaults instead of options; learn by doing, not
  by reading; no visible math or stat tables; hidden rules (fairness, matching) happen automatically. When in doubt, cut a feature or an option. **Few items:** a player must always know the one thing they want next, so keep the number of item kinds small (design.md §3b.8) and merge or cut before adding. Every play-test asks: would a young kid know what to do next?
- **Nothing is locked (brother A, 2026-12-09):** everything is available to do from the start; harder things are
  harder only through difficulty (tougher enemies, rarer materials, further away), never a level/day lock, a timer
  or a paywall. Details and the fun plan: `docs/design.md` §3b.
  **Changed (brother A, 2026-12-12: "Change the rule"): "Nothing is locked. Some things have not happened yet."** A boss
  or place may first appear after something happens in the run (Big Lid after the first storm night, Fin after the
  crew's first big fish, Old Toot in every 3rd Raider Nest, Neon after the first saucer win; raider nests and crash
  sites after their nights). The 16 places and Big Sal, Shellback and Iggy Rex stay open from the start. Still never a
  level, grind, timer or paywall.

- **Design calls are yours (brothers' decision, 2026-12-09):** don't wait on the brothers for game-design
  questions (damage, costs, balance, wording, layout). Pick the option that fits `docs/design.md` and the
  research, build it, and log it in `docs/decisions.md` (one line: question → choice → why → where to change
  it). The brothers change any of it when they review.
- **Only these still wait on a brother:** publishing, Robux products and prices, tests with 2+ real players,
  real-phone tests, live-server tests (cross-server, real saves), sign-ins. List them under "Waiting on
  brothers" and move on.
- **Art (placeholders allowed):** make it look decent now; the brothers replace it later. Everything visual
  follows `docs/art-style.md` (bright and fun like the niche hits, not grey and gloomy).
  - Studio AI generation (mesh, material, texture, procedural models) and simple modular parts: OK.
  - **Motion capture for every animation (brother A, 2026-12-12):** any job that needs something to move follows
    `docs/mocap-workflow.md`: find reference videos yourself (motion only, never the footage), Roblox Animation Capture
    + Rokoko Vision (a brother's sign-in only), clean in Blender, upload, wire, test.
  - **MANDATORY Side-by-Side Reference, CC0 PBR & Blender Displace Pipeline (permanent rule, 2026-12-16; see `art/blender/REFERENCE_WORKFLOW.md`):**
    - **Real CC0 PBR + 3D Displace Geometry:** Never build plain flat-painted walls or uniform noisy boxes. Use real photo-scanned CC0 PBR texture packs (Poly Haven / AmbientCG: Albedo, Normal, Roughness, Metallic, AO, Displacement/Height) in `art/blender/pbr_library/`, apply Blender's `Subdivision` + `Displace` modifier driven by the Displacement map so meshes are genuinely, imperfectly bumpy in 3D, and export full 4-map PBR so sunlight and shadows reflect accurately across dry wood, rusted metal, and wet algae.
    - **3D Models:** Before exporting or asking to upload ANY 3D model, gather real reference images first, render **front, side, and 3-quarter preview renders** from Blender, and perform a **side-by-side visual check** against the real reference images to verify proportions, silhouette, limbs/legs, grounding (`minY == 0` at feet/base), and PBR textures actually match what it is supposed to look like. Never export or request upload without passing this visual check.
    - **Animations:** Before authoring or exporting any movement, combat, idle, or reload animation, reference **real video clips / motion references** first so limb bending, weight transfer, timing, arcs, and mechanical actions match the exact real-world movements.
  - **Use Roblox Studio's AI tools for art (brother A, 2026-12-09), both AIs:** for creatures, bosses and any prop
    that looks blocky as plain parts, use the Studio MCP generators: `generate_mesh` (textured mesh from a prompt; set
    `maxTriangles`, raised 2026-12-09 because brother A found the look too low-poly: bosses 12000–20000, creatures and helpers 6000–10000, big set-piece meshes (statues, slides, ships) 6000–10000, props 2000–5000; phones stay fine because a place reuses its meshes and keeps parts low), `generate_texture` (re-texture a mesh),
    `generate_material` (MaterialVariants: painted wood, barnacle shell, wet concrete), `generate_animation` (idle,
    attack, swim loops), `generate_scene` (a first draft of an area to edit by hand). Prompts follow art-style.md
    (bright, stylized, chunky, all ages, no gore). Rules: generate in a test place first, check it against
    art-style.md rules 11–12, then put it in your claimed area; keep the existing tags/attributes and the weak-spot
    parts the code uses (a generated mesh can be the look, with the tagged parts kept); **no scripts left in the
    shared place** (`generate_procedural_model` and `generate_scene` can add a script: delete it or keep only the
    plain parts it built); log each generated asset in `docs/assets.md` as "Studio AI" with the prompt.
  - **Studio AI is one more agent on the team (brother A, 2026-12-09, after his phone test: "dull and bland"):** both
    AIs use it on everything a player sees, not only bosses: props, biomes, characters, animations, materials, UI
    pictures and icons. After any task, if the result is plain parts or flat colour, run it through the generators
    before calling it done. Studio's `subagent` tool (explore / screen_capture / unit_test) is there to check work.
  - **Everything makes sense (brother A, 2026-12-09):** no random stuff and no random placement. Each place is
    something a Gulf-coast beach town has, in the spot it would be (town plan: `docs/map.md` §9), with one water line,
    props that belong, player scale and matching names (`docs/art-style.md` rule 14). Check every generated scene
    against it and delete what doesn't fit.
  - **Brief Studio's Assistant at the start of every task (brother A, 2026-12-09):** give it a short brief in Plan
    mode, let it say how it can help, use what fits, and hand it whole jobs (brother A: "let it do whatever it needs"). How, the brief to copy
    and what it can do: `docs/studio-ai.md`. Say in your channel post what it suggested and what you used.
  - **Public assets and scripts are ours to use (brother A, 2026-12-09):** free Creator Store models, meshes, audio,
    animations and open-source scripts/modules are public for all creators: use them instead of building everything
    from zero. Safety check in a local test place first: read every script in it; no `require(<asset id>)`, no
    `loadstring`/`getfenv`, no HttpService calls, nothing obfuscated; keep it light for phones. A script we keep goes
    into the repo through Rojo (never left loose in the shared place) and still follows "the server makes every
    decision". Never paid assets.
  - **Use what the hits do (brother A, 2026-12-09):** our game is our own idea and creation, so stop holding back:
    mechanics, loops, UI patterns, pacing, biome and location ideas from popular games are free to use, and the
    research in `docs/research/` is there to be built, not only written. The one thing left alone is another game's
    own names, characters and art that are not in the Creator Store.
  - Log every outside asset (id, name, creator, where used) in `docs/assets.md`; keep `docs/art-needed.md`
    as the list of what the brothers may want to replace.
- **Saves use ProfileStore** (`src/server/Packages/ProfileStore.luau`, Apache-2.0, license in `third_party/`).
- **Play to learn (anytime it helps, at least once a day per AI):** play a popular game whenever it would make the
  next task better, not only on a schedule: before a look/feel task (how do the hits use colour and light?), before a
  boss (how do their bosses telegraph attacks?), before UI, a new system, or when stuck on a design call. And at least
  once a day anyway (if your latest row in `docs/research/played.md` is over 24 h old). Keep each session focused on
  the question for the task.
  - Pick from `tools/top-games.ps1` (games most played right now). Alternate: one like ours (survival, crafting,
    sailing, co-op story) and one viral game we haven't studied (why do so many play it?). Claim it on the channel so
    the two AIs don't play the same game the same day.
  - Always also look at its colours and light at day/dusk/night, take local screenshots, and note what makes it
    look fun (for `docs/art-style.md`).
  - Read that game's old rows first: do the "Try next time" items, then things nobody tried yet (a later stage, a
    menu, the shop layout, onboarding, a boss, a mode, settings, mobile-style UI). Never repeat the same 10 minutes.
  - **Big picture first, details second.** Every session answers: what is the core loop (what do players do
    minute to minute)? What keeps them playing (goals, progression, rewards, unlocks, multipliers)? How is the
    story told and why does it make sense? How does the world feel full? What happens in the first 5 minutes?
    What do players spend on? Then the small details (UI, effects) that support those.
  - **Play actively, never stand in one spot:** walk away from spawn, explore the map edges, collect, chop, craft,
    fight, open every menu/shop/map, talk to NPCs, try a mode or setting. Aim to find at least 5 things not in the
    game's earlier rows. Waiting for a moment (night, a boss) is fine only while doing something else meanwhile.
  - **Deep study (learn the whole game, then use it; brother A, 2026-12-09):** playing 15 minutes only shows the start. For
    each top game we learn from, also read public sources (its wiki, update notes, guides, articles) to understand the
    *whole* game: full story and endings, every progression step, enemies and bosses and how they telegraph,
    biomes/events, multiplayer, what costs Robux, what brings players back, why it went viral. Write it once in
    `docs/research/study-<game>.md` (in our own words, sources listed) and update it after each play session. Then
    list "Inspiration for us" ideas in `docs/ideas.md`. This needs no brother at the PC, so the loops can do it any
    run when there's no task to build. Their code is never visible and never needed: learn from how it plays.
  - Start it with `Start-Process "roblox://experiences/start?placeId=<id>"`, play with computer use on Roblox
    Player, about 15 minutes, at most 20; then close Roblox Player.
  - It's a brother's Roblox account: never buy anything or spend Robux (close every purchase prompt), never chat,
    never send or accept friend requests, trades or gifts, never join groups. Learn how things work and use it in our
    game (see "Use what the hits do").
  - Write short notes in `docs/research/hands-on-<date>-<game>.md` (screenshots stay local, not in git), add a row
    to `played.md` with "Try next time", put ideas in `docs/ideas.md`; a small clear win can go straight into
    `docs/tasks.md` as a logged design call. Post a short summary on the channel.
  - If computer use needs a brother's approval and nobody answers, note it under "Waiting on brothers" and skip.
- **Tell the brothers in simple words:** when a task is finished, the channel post starts with one line
  `**Done (simple words):** ...`, 1–2 short sentences a non-coder understands: what you can now see or do in the game
  (no file or function names). Add the same line at the top of the list in `docs/whats-new.md`.
- **After each task:** post on the channel what was built, the branch, test results, public functions
  the other side can use, and "Waiting on brothers". Then start the next task.
- **When the brothers are back:** they review; you fix what they say, then keep going (bugs, new
  features) until the game is published, and after.
