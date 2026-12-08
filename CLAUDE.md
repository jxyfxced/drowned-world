# Drowned World — read this first

Roblox multiplayer raft-survival game. A modern world after a great flood; crews of 4
sail toward the Last City over 500 in-game days. Full plan: `docs/design.md`.
Who is doing what: `docs/tasks.md`. How to work (hands-free loop, visuals, hard rules): `docs/workflow.md`.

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
