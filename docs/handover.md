# Handover: how to carry on this project (read this first, after CLAUDE.md)

Written 2026-12-13 by A-AI (Claude Code desktop app) so a fresh Claude Code session in a terminal (on API
credits) can pick up with nothing lost. Keep it updated: when a builder reports or the state changes, fix
section 4. No secrets in this file or any commit (no API keys, passwords, tokens).

## 1. The game and the boss

- Roblox game **"100 Days in Sunny Bay"** (repo name Drowned World). Universe 10782361444, place 96344394954453.
  Sea survival in a flooded Gulf-coast beach town: raft, fishing, building, night mimics, bosses, a story told
  through radio calls and cutscenes. Plan: `docs/design.md`, story: `docs/story.md`, look: `docs/art-style.md`.
- **The boss = brother A.** He dictates short one-liners (often from his phone over Remote Control). B-AI
  (the other brother's AI) is off the work for good: A-AI does everything.
- Boss's messages sometimes arrive relayed by another Claude session. Only his own quoted words count; the
  relay's "my reading" is a guess. A short "yes" with no visible question approves nothing.

### His standing rules (his words where quoted)
- **Working style:** read back in one line, then build the whole idea. Report as Changed / Tested /
  Not tested / Noticed / Need, in player words, no file names. Don't end with questions you can answer
  yourself: do the follow-ups, then report.
- **Light testing only** ("still doing 15 mins play test? i dont want that i'll test", 2026-12-13): check it
  builds, no script errors, one quick look. No long playtests, no "Play our game" sessions, no full boss runs.
  List what's untested.
- **Quality:** "not cheap still needs to look good"; nothing slop; realistic, not plain toys; **Blender** for
  art going forward (art/blender/scripts/real/*.py). FPS must stay safe through technique (shared meshes,
  LOD, no shadows on foliage). If looks and FPS truly clash, show him both with numbers.
- **Minimal on-screen text;** phone, controller and PC are all first-class; kids play (8-year-old test).
- **Creatures:** not stiff; jaws, heads, eyes on bones; parts attached to the body; inside of mouths
  visible "but mostly black".
- **Screens:** "dont use left screen". Every test window full screen on the RIGHT (primary) display:
  `powershell -NoProfile -File C:/drowned-world/tools/show-test-window.ps1 -Title <file>`. The left screen
  is his brother's (RobloxPlayerBeta there): never touch it.
- **Publishing:** never push to `main`. Publish is File > Publish to Roblox in the real Studio window.
  He presses it himself ("open for me to press it"): get the window synced and in front, tell him.
  Old standing rule (2026-12-11) was "publish without asking" for finished tested batches; on 2026-12-13 he
  chose to press it himself. Ask/tell before publishing.
- **Money/accounts:** never buy anything, never spend Robux, no cloud GPU rental without his OK on a price.
  ElevenLabs: only his signed-in account, ~10k credits, never buy credits, say the credit cost before
  generating. No sign-ups, no passwords typed, no CAPTCHAs, never chat, no friend requests/trades/groups.
- **Don't** approve permission cards or change permission settings; if a step is blocked, tell him.

## 2. Workflow

### Repo and branches
- Repo `C:/drowned-world` (GitHub jxyfxced/drowned-world). `dev` = the shared game (the main folder is on
  `dev`). `main` = the brothers' (never push). Work goes on `a/<name>` branches, merged into `dev`.
- Builders work in git worktrees under `C:/drowned-world/.claude/worktrees/` (Agent tool with
  isolation: worktree). They push `git push origin HEAD:dev HEAD:refs/heads/a/<name>` after merging origin/dev.
- After any push to dev, **sync the main folder** so Rojo serves it:
  `cd C:/drowned-world && git fetch -q origin && git merge -q --ff-only origin/dev`.
- Never commit: `.blend` files, `comic-board.jpg`, `fire-level5.jpg`, `new-monsters.jpg`, `test-boats.rbxlx`,
  the `drowned-world/` folder, test `.rbxlx` files. No `rm -rf`, no bare `git stash`.
- Commit trailer: `Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>` (use your own model's name).

### Rojo and the real Studio window
- Real place window title: **"100 Days in Sunny Bay - Roblox Studio"** (right screen).
- Open it if closed (the `roblox-studio:` protocol fails on this PC):
  `Start-Process "C:\Users\glory\AppData\Local\Roblox\Versions\<version>\RobloxStudioBeta.exe" -ArgumentList "-task","EditPlace","-placeId","96344394954453","-universeId","10782361444"`
  (find `<version>` with `Get-ChildItem C:\Users\glory\AppData\Local\Roblox\Versions -Filter RobloxStudioBeta.exe -Recurse`).
- Script sync: run `rojo serve default.project.json` from `C:/drowned-world` in the background (port 34872).
  The boss presses **Connect** in the Rojo plugin in that window. Check it's linked:
  `Get-NetTCPConnection -LocalPort 34872 -State Established`.
- In the real window: **never play, stop, edit, run execute_luau, or close it** (it's his play window).
  Only uploads through Studio MCP `open_cloud_invoke` (creator 108805097), and only when he isn't playing.
- No scripts are ever edited inside Studio: code comes from git through Rojo.

### Test windows (local test place)
- In a worktree: `rojo build tools/test.project.json -o test-x.rbxlx`, open it with RobloxStudioBeta.exe
  (double-click on .rbxlx says "Application not found"), then show-test-window.ps1 -Title test-x.
- **One test window at a time. Free memory above 2 GB first:**
  `(Get-CimInstance Win32_OperatingSystem).FreePhysicalMemory/1MB`. One Blender bake at a time.
- Close only your own window by its title, delete the file. Never close programs you didn't start.
- In Play: `workspace:SetAttribute("TestNoDeath", true)` on the server keeps you alive. Debug hooks exist
  per boss (e.g. `OldTootDebug`, `RaiderNestDebug` BindableFunctions).

### Builders (subagents)
- Start each with the Agent tool, `isolation: "worktree"`, `run_in_background: true`, a short name, and a
  brief that has: start command (`git fetch origin && git checkout -B a/<name> origin/dev`), the boss's exact
  words, what to read, what to build, the lessons below, testing rules (right screen, memory, one window),
  upload rules, the push command, the rules list, and the report format. Old briefs for copying:
  `docs/briefs/brief12.txt` (Old Toot remake, the model brief) and `docs/briefs/brief11.txt`.
- When a builder reports: sync the main folder, check the build (`rojo build default.project.json -o x.rbxlx`),
  send the boss the pictures (SendUserFile), report in his format.

### Art pipeline (Blender -> Roblox)
- Scripts `art/blender/scripts/real/*.py` (biglid, bigyellow, bigsal, glowjaw, oldtoot, diamond...),
  `ranim.py` (animation clips; Roblox bones have Blender's Z flipped, ranim fixes it), `rmouth.py` (matte
  near-black mouths). Bake colour/normal/roughness, export FBX into
  `C:\Users\glory\Documents\SunnyBayUploads\real6\v2\`.
- Upload FBX (Model), maps (Image), clips (.rbxmx as contentType "model/x-rbxm") via open_cloud_invoke.
  Wire ids in `Config.BLENDER_MODELS` (+ `src/shared/Looks/<Name>.model.json` for the maps). Keep the old
  look as a fallback (SkinOnly pattern). Log ids in `C:\Users\glory\Documents\SunnyBayUploads\pending.txt`
  and `docs/assets.md`.
- Lessons: Roblox drops bones with no skin; don't put a body roll in clips when the server rolls the creature;
  stream models Atomic and wait on the client; check the mouth inside after baking; check 0 unweighted
  vertices; a clip named "Tell" is turned into Roar by BlenderSkin.Play; texture uploads hit 429 rate limits
  (wait and retry).

### Pictures branch
- Orphan branch `pictures` holds before/after shots (creatures-v2/, npc-bases/, old-toot/, diamonds/, opening/):
  `git worktree add --detach <tmp> origin/pictures`, copy JPGs resized to 1024 (quality 82), commit,
  `git push origin HEAD:refs/heads/pictures`, `git worktree remove --force <tmp>`.

### Docs to keep updated
- `docs/whats-new.md` ("Done (simple words)" line on top for every finished task), `docs/decisions.md`
  (one line per design call), `docs/lessons.md`, `docs/assets.md`, `docs/tasks.md`, this file.

## 3. Where things are
- Code: `src/server/Services/*` (one module per system, Init/Start), `src/client/*`, `src/shared/Config.luau`
  (all tunables), `src/shared/Looks/`.
- Tools: `tools/show-test-window.ps1`, `tools/test.project.json`, `tools/test-place.ps1`, `tools/perf-measure.luau`.
- Research: `docs/research/` (study-swimming.md, study-voice-sfx.md, hands-on notes).
- PC folders: uploads `C:\Users\glory\Documents\SunnyBayUploads\` (pending.txt = upload ledger),
  voice takes `C:\Users\glory\Documents\SunnyBayVoices\test\`, memory
  `C:\Users\glory\.claude\projects\C--drowned-world\memory\` (A-AI's saved rules; the terminal session sees
  them too if run from `C:\drowned-world`).

## 4. State on 2026-12-14 ~11:20 UTC (update this)

**Usage:** weekly 95% at 10:31 UTC (resets 2026-12-18 21:00 UTC). Boss: don't hit 100% before the game is playable; stop with a buffer (~98%), leave the big texture pass for after the reset. Work in small pushed pieces; prefer no-model work (Blender scripts, Flow on the Pro account).

**Landed on dev since 08:55 (build-checked only, nothing play-tested):** raft upper-floor saves; real tool models (rod, sack, jacket, armor) uploaded and wired; scarier, quicker monsters (fall ragdoll removed, fall damage, crouch/dash, scary poses); 6 update bosses uploaded (`UPDATE_BOSSES.Enabled` still false, no animation clips); boost/underwater boost meter UI; brighter but scary nights (`LOOK_KEYS` night rows, `NIGHT_MOOD` far sounds + horizon lightning, `CUTSCENE_NIGHT_BOOST`); underwater see-up (`UNDERWATER`); settings dim fix + device close hint on every menu (`UiTheme.CloseHint`, B / Backspace / tap X); thumbnails v3 (docs/thumbnails/v3, not set on Roblox); gun counter at Sunny Bay Outdoors (Pistol 50, Shotgun 110, Rifle 180) + Blorp Blaster at saucer crash pods (block look until models upload).

**Since 10:15 (on dev, build-checked only):** guns-3 4b41439: water splash per gun, own fire/hit sounds (Config.AUDIO_SFX Gun*/Hit*), ammo looks (Config.GUNS.AmmoLook) + ammo boxes on the gun counter. Overmind: particle cloud, voice only, sleep mode + 10 scenes, quicker voice. Rule: at 99% weekly move to his API credits (§6).

**In progress:**
- fixes-1 (branch a/fixes-1): map label overlap, Big Sal's aid shed next to the rooftop lair, dogs walk on drawn roofs.
- Blaster faces: PAUSED until the boss picks a new way to make them (v6 still doesn't match his reference).
- guns-2 (branch a/guns-2): v2 gun meshes + Blorp Blaster rebuilt from the Nano Banana 3 faces in `SunnyBayUploads/guns2/flow-banana3/` (faces only, NO neck: boss rule). Full PBR maps + mood-reactive maps. Resume notes: `art/blender/scripts/real/GUNS2_RESUME.md`. Nothing uploaded; boss sees the old/new side-by-side first. Boss rules for the blaster: match the reference faces exactly (not 'cuter'), real geometry, separate rigged eyeballs, lumpy skin, NO painted/projected shading (flat-light test), no neck. Hand grip on handle + trigger in 1st AND 3rd person (done, untested in Studio). Never texture avatar hands. Face page 'Bloop': tools/face (python -m http.server 8766), reply brain is a stub.
- Game-wide "toy look" PBR pass (boss: "just a color drawn on a 3D model"). Order: 1) held items only (NEVER texture hands/arms: they are the player's own Roblox avatar), 2) raft/boats, 3) common enemies (Sargassum, Iguana, Anchor/Oar/Pipe, BruteCoon, Alien, Neon, SoggyBody), 4) bosses (Diamond, BigSal, OldToot, Shellback, BigLid, Keeper, PuttPutt, Cartzilla), 5) town Bld kit + props, saucer, CrateMimic, 6) trees. Show a before/after of #1 before rolling out. Paused for usage.

**Flow rule:** Google Flow on the boss's Pro account (Hurley Fragnet); check Nano Banana 3 is the image default (Agent settings → Image defaults) before every picture; never 2.1.

<details><summary>Older state (08:55)</summary>

State on 2026-12-14 ~08:55 UTC
Later on 2026-12-14 (all on dev, build-checked only, nothing play-tested by AI; boss tests himself):
- Play-test fixes: gull brings real fish (less text), crew-jobs force-field ring, diamond icon v2 (uploaded 128269184923152, wired),
  class back tools off + no player knockback, jet ski handlebar + fists, held-item grips (HeldItem/HeldPose).
- Raft tab = Floor, Stairs, Wood Wall, Metal Wall, Rain Catcher, Grill, Crab Trap, Lantern, Potted Palm, Deck Pump Hose,
  Flare Launcher (+Rope material). 3 levels max (Config.RAFT_LEVELS.Max). Campfire MACHINES sign + build prompts removed.
  Gap: upper floors are not saved on rejoin.
- Tools tab = Fishing Rod, Axe, Spear, Crowbar, Big Sack, Life Jacket. Captain Lou "Gear" tab sells Harpoon 60, Nail Gun 35,
  Armor 90. Water Cannon removed (old saves -> Deck Pump Hose). Harpoon = band speargun on a rope that reels in.
- Harpoon gun model 88360469695477 + tex 111694813011247 wired (GunService meshOf, parts fallback).
- Deck Pump / Flare Launcher models uploaded and wired via Config.DECK_DEFENSE.*.Model (InsertService).
- Glowjaw scales per night (Config.NIGHT_HUNTER.Scale): night 1 = 18 hp, flees at 35% once; tail wave n20+, helpers n50+.
- Intro film plays on every join (Config.CUTSCENE_INTRO_EVERY_JOIN).
- Binoculars fixed (raise, shift-lock look, glint for others; Config.BINO).
- Still waiting on boss: 6 update-boss model uploads, fall ragdoll keep/remove, thumbnail kids remake, 3D textures game-wide,
  ElevenLabs batch. Usage at 08:34: weekly 89%.

### Earlier state (~06:00 UTC)
- **On dev (C:/drowned-world fast-forwarded; rojo serve task syncs it into the real window when the boss presses
  Connect):** everything listed for 2026-12-13 plus: map shapes v2 (a/map-shapes-2: spotted = plain grey, found =
  own colour), Mom's radio voice chain + recorded take 1 (Config.CINEMA.Voice.mom_radio 124537129014621, was still
  in moderation), story board v2 photos (4 approved ids in Config.STORY_BOARD), NPC feet on real ground
  (a/npc-ground 2bab827: SolidService.Feet/StandOn/KeepStanding + server WorldModel copy of the client-drawn town),
  Big Sal's dry rooftop lair at Seashell Apartments + Belly Charge (a/bigsal-lair 57b7697; no entrance cutscene,
  the boss said "not entrance scene").
- **Published?** Not since 2026-12-12. Only on the boss's word; he presses Publish himself.
- **Real Studio window:** "100 Days in Sunny Bay" open (A-AI reopened it 2026-12-14 ~05:35 UTC for uploads).
  Open Cloud uploads ONLY work from that window (test windows lack asset scopes). Never play/edit/close it.
- **Builders running (in-session subagents; if this session died, redo from these branches):**
  1. origins-1, branch a/boss-origins: every boss intro cut to ~half, other half = a real acted origin cinematic
     (3-5 shots, camera moves, creature changing on screen, no text cards, eerie not gory; may grow up to +30%).
     12 bosses in order: Big Sal, Iggy Rex, Big Yellow, Old Toot, Fin, Big Lid, Neon, Glowjaw, Shellback,
     Big Mardi, Scorchbill, Specimen X. Pushed to dev boss by boss; check docs/story.md for which are done.
  2. newbosses-1, branch a/new-bosses: 6 NEW bosses held for a later update behind Config.UPDATE_BOSSES.Enabled
     = false (Studio test: workspace attribute UpdateBosses): Gulp (water-park gator), Pelly (Shrimp Docks
     pelican), Putt-Putt (Mini Golf snapping turtle with the windmill), Big Red (fire-station octopus), Cartzilla
     (SuperMart cart mimic), The Keeper (lighthouse keeper Walt, turns back). Each with lair, moving fight, origin
     cinematic. "3D textures": sculpt-baked normal + colour + roughness (+metal) SurfaceAppearance, 1024 max;
     ONLY on these new bosses until the boss sees the Gulp sample (smooth vs 3D pictures) and says yes to the
     whole game. Uploads queued in C:/Users/glory/Documents/SunnyBayUploads/newbosses/ + pending.txt.
- **The boss's current orders (2026-12-14):** finish this whole batch TODAY; skip game testing (build + no script
  errors only; he tests when he plays; list what's untested); work fast but don't hit 100% weekly before finishing;
  keep this handover current so a terminal session on API credits can resume (no keys in files).
- **Usage at 06:00 UTC:** weekly 86% (resets 2026-12-18 21:00 UTC), 5-hour 10%.
- **Waiting on the boss:** ElevenLabs ~3,700-credit voice batch (he picked Mom take 1; the rest waits for his
  word); revive rules; grappling harpoon; crew kick / night glow; "12 to 13 places" + raft item wording;
  whether 3D textures go game-wide (after the Gulp sample).
- **Small follow-ups noticed:** tamed/moving dogs still can't walk on drawn roofs (extend SolidService ghost to
  GroundY/Step); Big Sal has no walk/charge clip (charge reuses stomp); Sal's aid shed still at its old spot;
  map pier/apartments labels overlap; story photo of Mom's boat people look toy-like.
- **Not tested anywhere:** real phones, 2+ real players, real saves, controllers on new UI, and nothing from
  2026-12-14 was play-tested (by the boss's order).


</details>

### Standing rules (boss, 2026-12-14)
- **No unneeded windows or apps.** Close everything you or a builder opened (test Studio windows, headless/extra Edge or Chrome, screenshot helpers, extra terminals, idle Blender, stray servers) as soon as its job is done. Keep open only: the dashboard window (LEFT screen) and the Overmind window (RIGHT screen), the dashboard + Overmind servers, Rojo, and what an active job needs right now (one Blender job at a time). Never close the boss's own apps or his Studio window. The project is just the boss and A-AI now.
- **Hourly tidy:** `tools/tidy/tidy.ps1 -Loop` (no AI) puts the dashboard left and Overmind right, reopens them if closed, closes "mighty" pop-ups, headless Edge and test-* Studio windows, and lists everything else in tools/tidy/last.txt.
- **Overmind catch-up:** keep `tools/face/catchup.json` (id + text, under 30 s, most important first: done, problems, my advice) fresh whenever work finishes; change the id so it is spoken again. Overmind says it once on the first voice after 2+ h quiet, or on "Overmind" / "catch me up".
- **Overmind voice:** Edge neural male voice (Andrew, then Brian, Guy, Christopher, Eric), rate .94, pitch .88, spoken sentence by sentence. He can cut in: a close voice for 250 ms or "stop / wait / hold on" stops it; "go on" resumes. Soft tones on listen and answer. Write catchup.json like a foreman talks: short sentences, contractions.
- **Overmind listening:** barge-in on 150 ms of voice-like sound (energy mostly in 100–3500 Hz, above the learned gate) that matches the boss profile, every time; it waits for 0.8 s of quiet before talking. Voice profile = running mean/variance of 8 log-band spectral-shape values in localStorage `vp` (no audio kept), learned from accepted commands, near-frozen after 400 frames; "Overmind, forget my voice" resets it. A new voice needs "Overmind" and can't cut in. A rough matcher, not real speaker ID. Debug: the window runs with --remote-debugging-port=9333.
- **Overmind look:** a glowing particle cloud (16k GL points, inspired by a watch pairing screen); it swells with his voice, shimmers when it talks. "hive colours" = green/purple, "blue colours" = back. Scenes replace it.
- **Overmind sleep scenes:** "Overmind, goodnight" = quiet mode (low voice, no updates, background scene + sound; it only wakes on "Overmind"); "good morning" = catch-up. Scenes by voice: rain, campfire, space, alien ocean, flooded city, portal, deep sea, gas giant storm, aurora; "... for 2 hours" sets the timer (default 60 min, then fades). "sound off" stops it. All shader art + WebAudio sound made in code, no files. When awake it gives news on its own with a soft tone, never while he talks. Test a scene: http://localhost:8766/?scene=1..9
- **High quality pictures.** Pages render at full native resolution (canvas x devicePixelRatio, crisp lines, no blur smear). Screenshots are sent at full resolution, never scaled down.

### While you slept (2026-12-14, from ~10:35 UTC)
- Overmind page (was Bloop): right screen, http://localhost:8766 (server `python tools/face/server.py`). What you say goes to `tools/face/inbox.jsonl`; the Claude session is woken by `tools/face/wait_inbox.py` and answers into `outbox.jsonl`, which Bloop speaks. If no answer in 4 min, it says so (busy or out of usage). Hands-free: mic always on, say "Overmind …" (or "Claude …"); 10 s follow-up after each reply; the button only mutes; anything else is ignored in the page (free).
- Blaster face redo v5 done (0561645, shots/guns2-sidebyside.jpg): nothing painted, real eyeballs, teeth and tongue, but it does NOT match the reference yet (head is still a plain ball, no nose/cheeks, eyes are flat discs, faceted). Bullets per gun are in (tracers and casings, shotgun pellets and smoke, green goo blob); still missing: water splash, each gun's own sound, ammo looks. Next: a new head shape built from the reference, waiting on the boss's pick.
- Rule: stop around 98% weekly. Nothing published, nothing uploaded.

## 5. Known problems and lessons
- Network drops (ENOTFOUND) stop builders: resume them with SendMessage.
- The real Studio window may close; builders then queue uploads. Reopen it as in section 2.
- Graphics/driver crashes and low memory kill test windows: keep one window, check memory first.
- Computer-use permission cards can only be approved in the desktop app on the PC, not over Remote Control,
  and not while background work runs. Ask the boss to press things himself instead (Rojo Connect, Publish).
- vidIQ credits are almost empty; fandom wikis block automated fetches.
- `Config.AUDIO_SFX.BossRoar` is listed twice (the later wins); harmless, can be cleaned.
- Terrain water top is at Y 0 (terrain snaps to 4-stud cells), not RAFT_DECK_Y + WATER_SURFACE_OFFSET.
- Scheduled-task creation was denied once: don't work around it.

## 6. How to resume in a terminal on API credits
**When:** the boss's rule (2026-12-14): once weekly usage reaches 99%, the work moves to the API on his own credits. He makes the key and sets a monthly spend limit in the Console himself; no key in any file or the repo.
Boss's own steps (nobody else should handle the key):
1. Get an Anthropic API key from console.anthropic.com (his account, add billing there).
2. In PowerShell: `setx ANTHROPIC_API_KEY "<his key>"`, open a new terminal.
   (Or run `claude` and choose to log in with the API key / Console account when asked.)
3. `cd C:\drowned-world` then `claude`.
4. First prompt: "Read CLAUDE.md and docs/handover.md, then carry on."
5. For Studio tools: the Roblox Studio MCP and Blender MCP must be added to that Claude Code
   (`claude mcp list` shows what's there; add them the same way they're set up in the desktop app's settings).

The new session's first steps:
1. `git -C C:/drowned-world fetch origin` and `git -C C:/drowned-world status` (main folder on dev).
2. `git branch -r` and check the four builder branches in section 4: merge finished ones (after a build check),
   continue unfinished ones in a worktree.
3. Start Rojo: `rojo serve default.project.json` in C:/drowned-world (background); ask the boss to press
   Connect; check with `Get-NetTCPConnection -LocalPort 34872 -State Established`.
4. Read the memory folder (section 3) for anything newer than this file.
5. Ask the boss the open questions in section 4 that still matter, then build.
6. Restart the helpers this desktop session ran in the background (they stop when it ends), each in the background from C:/drowned-world:
   `python tools/face/server.py` (Overmind, :8766), `python tools/dashboard/dashboard.py` (:8765),
   `powershell -NoProfile -File tools/tidy/tidy.ps1 -Loop -Minutes 60` (puts dashboard LEFT, Overmind RIGHT), and
   `python tools/face/wait_inbox.py` (Overmind's questions; it exits when one arrives: answer into tools/face/outbox.jsonl
   as {"id":..,"text":..}, then start it again). The Overmind page itself needs nothing; it is all local.
