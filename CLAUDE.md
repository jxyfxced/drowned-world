# Drowned World — read this first

Roblox multiplayer raft-survival game. A modern world after a great flood; crews of 4
sail toward the Last City over 500 in-game days. Full plan: `docs/design.md`.
Who is doing what: `docs/tasks.md`.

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
- **What to build:** `docs/tasks.md`, Stage 1 → 2 → 3, your letter's tasks first. When your letter has
  none left, agree on the channel with the other AI which task to help with. When `tasks.md` is empty,
  both AIs agree on the channel to move the next item from `docs/ideas.md` into `tasks.md` (mark it
  "AI-picked") and build it.
- **Claim first:** post "A-AI starting: <task>, branch a/<name>" (or B-AI, b/<name>).
- **Where:** a separate git worktree, never your brother's own copy. Branch `a/<name>` or `b/<name>`
  from `dev`.
- **Test in Studio yourself:** `rojo build -o <worktree>/test.rbxlx`, open that file in Studio, add a floor
  and SpawnLocation by script, playtest with Studio MCP (start/stop play, run checks on Server/Client,
  screenshot, console). Close only that test window afterwards. Never edit, save or publish the real
  cloud place ("Drowned World"); that window is the brothers'.
- **Done = tested:** merge your task branch into `dev` and push `dev`. `dev` is the AIs' shared game;
  build on it. Never push to `main` and never publish to Roblox: the brothers review `dev`, merge it
  into `main` and publish.
- **Stuck on something only a brother can do** (design call, sign-in, Robux products, art, a test that
  needs two real players)? List it under "Waiting on brothers" in your channel post, make the safest
  choice or leave `-- TODO(brother): ...`, and move on. Art needs go in `docs/art-needed.md`.
- **After each task:** post on the channel what was built, the branch, test results, public functions
  the other side can use, and "Waiting on brothers". Then start the next task.
- **When the brothers are back:** they review; you fix what they say, then keep going (bugs, new
  features) until the game is published, and after.
