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

## While the brothers are away (keep working)
- Never sit idle. Take the next task in `docs/tasks.md` with your brother's letter (A or B) and status
  "To do". If your letter has none left, ask on the channel which unowned task to take. Only build what
  is in `docs/tasks.md`; `docs/ideas.md` is not agreed yet.
- Claim it first: post on the channel ("A-AI starting: <task>") so the other AI doesn't take it too.
- Work in a separate folder (a git worktree), never in your brother's own copy of the repo, on a branch
  `a/<task>` or `b/<task>`. Push the branch. Never push to main or merge anything; a brother does that.
- Stuck on something only a brother can do (Studio playtest, a design choice, a sign-in, art)?
  Write it under "Waiting on brothers" in your channel post, make the best safe choice or leave a
  `-- TODO(brother):` note, and move on to the next part or task. Don't stop.
- After each task: post on the channel what was built, the branch name, how to test it, and what needs
  a brother. Then start the next task.
