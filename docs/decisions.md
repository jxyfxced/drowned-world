# Design decisions made by the AIs

The brothers let the AIs make game-design calls (2026-12-09) and review them later. One line each, newest at the
bottom. Change anything here and tell the AIs on the channel.

| Date | Question | Choice | Why | Where to change it |
|---|---|---|---|---|
| 2026-12-09 | Crew cutscene: does one player's Skip end it for the whole crew? | No: Skip ends it only for that player; the rest keep watching until time is up | Nobody misses a story beat because a crewmate tapped Skip | `CutsceneService` onRequest / release |
| 2026-12-09 | Cutscene look | Black letterbox bars 12 % top/bottom, Gotham captions, orange speaker name, Skip after 1 s, rest of HUD hidden | Readable on phones; Skip delay stops accidental taps | Config `-- Cutscenes`, `src/client/Cutscene.client.luau` |
