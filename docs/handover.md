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

## 4. State on 2026-12-13 (update this)
- **On dev (synced into the real window):** remade bosses (Fin, Neon, Big Lid, Shellback, Iggy Rex, Big Sal,
  Glowjaw, Old Toot), Big Yellow, 4 NPC bases + traders' market, daily Diamond chest (20-150, face Diamond icon,
  favorite card), no job hats on avatars, water feel + climb-out + PlayerSafetyService (fall safety net),
  SolidService (creatures don't clip) + BreakInService (smash/break/kick into closed rooms), sound study doc,
  smaller downed screen + revive animations for every case + "Scenes" setting (a/downed-ui), less repetitive
  NPC lines via shared LinePicker (a/npc-voices), Blender palm + live oak trees via TreeLook (a/leafy-trees),
  rigged Blender dolphins with pods/leaps/curious (a/dolphins), JointUtil fix for AnimationConstraint avatar
  joints (a/fix-joints), 127 drawn icons replacing run emoji via Icons + IconSwap (a/game-icons), map places
  drawn as real shapes, grey until found, yellow dashed ring when spotted (a/map-shapes). dev = f0c2ef3+.
- **Published?** Unknown. The boss was told everything is ready and he presses Publish himself. Ask him.
  The real Studio window closed by itself (low memory) late on 2026-12-13; reopen it for the boss.
- **No builders running** at the last update. All branches above are merged into dev.
- **Waiting on the boss:**
  1. ElevenLabs: he said "yes" to 660 credits for 3 takes of Mom's radio call, but ElevenLabs isn't signed in
     in the built-in browser. He signs in (Ctrl+Shift+B in the desktop app) or says to use his Chrome. Whole first
     batch ~3,700 credits (plan in docs/research/study-voice-sfx.md) waits until he hears it. Also needs the radio effect + music
     dip on recorded takes (touches Voice.luau; after a/npc-voices merges).
  2. Revive rules: as built, crewmates revive free, strangers need a Medkit, stim only on yourself, wake on
     raft after the timer. He'd said teammates use a Medkit and randoms only a stim. Change or keep?
  3. Grappling harpoon (movement tool): build it?
  4. The 6 new bosses' stories (docs/story.md drafts): approve?
  5. Old test voices: keep or swap.
  6. Map: binocular-spotted places grey with a yellow dashed ring, or faded colour? (one line in MapDraw.SetPlace)
  7. Dec 12 phone play-test leftovers: crew kick (not built), "a little light in the bits" at night (faint
     glow on things and around you, not full light; not clearly built), "12 to 13 places" and a raft item
     (unclear wording; ask him).
- **Older open tasks (docs/tasks.md):** Revive hold (partly covered by DownedService), first day too short for
  late joiners, key letters on phone buttons, math rows -> icons, save crew chest + fire level.
- **Not tested anywhere:** real phones, 2+ real players, real saves (daily chest across rejoin, UTC reset),
  controllers on new UI, boat exit at sea, real map closed rooms (the break-in check runs on start).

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
