# How Claude works on this project (hands-free mode)

Claude does the building, testing and fixing. The brothers review, correct, and own the visuals.

## The loop (one task at a time)
1. **Pick** the next "To do" task in `docs/tasks.md` for the brother you're working with (A or B).
   Say in one line what you're about to build.
2. **Branch:** `git checkout -b feature/<short-name>` from an up-to-date `main`.
3. **Build** in `src/` following `CLAUDE.md`. Tunable numbers go in `src/shared/Config.luau`.
4. **Test it yourself** before showing anyone:
   - Make sure `rojo serve` is running (start it in the repo folder if not) and Studio is connected.
   - Use Studio MCP to run a playtest and read Output. Fix every error from our code.
   - Take a screenshot of the result in Studio.
5. **Show** the brother: screenshot + 2–3 lines on what changed and how to try it (keys to press).
   Ask: "Keep it, change something, or scrap it?"
6. **Apply corrections** they give, re-test, show again.
7. **Ship** when they say it's good: commit, `git push -u origin feature/<short-name>`,
   merge into `main` (fast-forward) and push `main`, then mark the task Done in `docs/tasks.md`.
8. Move to the next task, unless they say stop.

## Visuals: the brothers are hands-on here
- Build with **placeholders**: plain parts, simple colours, simple UI. Name every part and
  UI element clearly (e.g. `RaftFloor_1x1`, `DayCounterLabel`) so it can be re-skinned.
- Keep visual settings (colours, fonts, image IDs, sizes) in `src/shared/Config.luau`
  or one `Theme` table, never scattered through code.
- When a feature needs art (textures, models, icons, sounds), add a line to
  `docs/art-needed.md`: what it is, where it goes, size/shape. Don't hunt for free models yourself.
- When the brothers give a texture or model, wire it in and show the result.

## Hard rules
- Never spend Robux, buy anything, accept purchase prompts, or publish/make the game public.
- Never change Roblox, GitHub or Windows account settings.
- Never insert Toolbox/free models that contain scripts (backdoor risk).
- Don't delete anything you didn't create without asking.
- Ask before big design decisions (see `docs/design.md` §6 open questions). Small ones: decide, mention it.
- Prefer files + Studio MCP over clicking the screen. Use computer use only for what those can't do
  (seeing the playtest, GitHub Desktop, Studio menus with no MCP equivalent).

## Saving usage
- Read only the files the task needs. Short status lines, not essays.
- One feature per branch. If the conversation gets very long, finish the task, push, and suggest a fresh session.
