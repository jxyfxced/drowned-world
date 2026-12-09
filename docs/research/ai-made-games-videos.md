# What goes wrong when people make games with AI (YouTube research)

Date: 2026-12-09. Researcher: A-AI (subagent).
Goal: learn the problems people hit when they build games with AI (mostly Claude / ChatGPT agents in Roblox Studio),
and how they fixed them, so "100 Days in Sunny Bay" avoids the same mistakes.

**Method.** YouTube search for "I made a Roblox game with AI", "vibe coding a game", "Claude made a game",
"I let AI build my game", "ChatGPT made a Roblox game". I kept only videos with over 40,000 views, one per creator,
Roblox first. The vidIQ account had no credits left (4 credits, tools cost 5), so nothing was paid; transcripts were
read from YouTube's own "Show transcript" panel instead. Everything below is paraphrased; at most one short quote per
video.

**Bias warning.** Several videos are sponsored by an AI tool (ForgeGUI: tef, LanceyPoo; Fish Audio: AI PILLED;
Ropilot's video is the tool maker's own channel). They tend to praise the tool. The problems they admit are the useful part.

**Reality check.** None of the Roblox games here went viral. Results after paid ads: 241 visits in a day (tef),
about 1 real player (LanceyPoo), 1,300 plays from 81k impressions (Dumble), peak 10 CCU (Potter), 19 Robux (AI PILLED).
Ads bring people to the door; a weak first few minutes sends them away.

---

## 1. tef — "Building a Viral Roblox Game with AI [FULL PROCESS]"
- 440,626 views, Oct 2026. https://www.youtube.com/watch?v=OfObWnrucRY
- **Game:** "Untitled Bandit Beater", a tower-climbing sword brawler (floors of bandits, a mini-boss per floor, blacksmith,
  skill trainer, shop, quests, parties). Built with Claude Opus through the ForgeGUI tool, 4 big prompts of 2–4 hours each.
- **Problems and fixes:**
  - Restarted the whole game because the earlier version looked bad. Fix: researched what looks good on Roblox first
    and gave the AI reference images to copy the style from.
  - Bosses had no real move set. Fix: a prompt to give every boss its own, character-fitting attacks; checked in the next test.
  - Menus and popups had no close (X) button. Fix: asked for a UI clean-up pass on every screen.
  - Staircase pieces not connected (gap in the map). Survived two prompts; only fixed in the final pass. Small
    geometry gaps are easy for the AI to miss.
  - Character creator copied another hit game too closely; face too small and not applied; you could attack during the
    loading screen; spawned on a box. Fix: several rounds of "fix these small details" prompts.
  - Sword swing did not feel like a sword. Fix: animation rework prompt.
  - Floor 2 too hard without potions. Fix: made potions easy to buy; added a starter pack.
  - Multiplayer was not tested until the very end ("I didn't even test that yet").
  - After publishing, a real playtest found more errors. Fix: fixed them before starting ads.
  - Cost: each prompt took hours and about $30 of subscription usage.
- **Quote:** "It's a good thing I did that because I found a few errors" (about playtesting the published game).

## 2. Cole — "I Made a Viral Roblox FPS Game With AI"
- 60,185 views, Nov 2026. https://www.youtube.com/watch?v=LcKyKd27L0U
- **Game:** "One Gun", a murder-mystery-style shooter (one revolver on the map, everyone else has knives), with cases,
  skins, ranked mode and shop. Claude (Fable) for 7+ hours of prompts, then GPT Astra.
- **Problems and fixes:**
  - First version: dusty UI, ugly knife, arms looked bad, character ran in place, lots of glitches. Fix: one big
    follow-up prompt per version, then playtest.
  - No sprint, so the game felt slow. Fix: added sprint and slide.
  - Asked the AI to ask him 6 clarifying questions before starting, and to rank three game ideas. Useful start.
  - Tutorial was unclear ("I don't know where it wants me to sprint"). Fix: a prompt to completely redo the tutorial;
    final one puts you in a match fast with "low friction".
  - Asked the AI to study top FPS games and copy their UI flow. It replaced the detailed Wild West map with a very
    simple arena, because kids on phones need to see what's going on.
  - Bots were dumb (stood in corners, didn't chase). Not fully fixed.
  - Leftover UI glitches (a yellow line through the UI) that "you can tell it's AI".
- **Quote:** "Simplicity is better for the most case."

## 3. LanceyPoo — "I Tried Making a Viral Roblox Horror Game With AI"
- 64,406 views, Oct 2026. https://www.youtube.com/watch?v=H3jeT0IGUKw
- **Game:** "NoClip", a Doors-meets-Backrooms co-op horror game (elevator lobby for 4, themed floors, hiding spots,
  puzzles, monsters). Claude Opus via Roblox Studio MCP plus ForgeGUI for assets.
- **Problems and fixes:**
  - Didn't want to copy one game. Fix: blended two popular ideas into a new one.
  - Gave the AI a folder of 24 reference images before the first prompt. First pass already looked decent.
  - Claude alone makes weak-looking models. Fix: used an asset-generation tool for every model.
  - Texture glitches and odd spots. Fix: a "fidelity pass" prompt whose only job is to clean up visuals.
  - Lobby felt empty. Fix: rebuilt lobby with 4 elevators, reception, and a picture of a city plus a parking lot
    outside so the world feels bigger.
  - VHS screen filter was annoying. Fix: made it a setting, off by choice; added a proper settings menu (field of view etc.).
  - Monsters needed rules players can learn. Fix: each monster has one clear rule (hide under the bed, stay in the light,
    don't look) and a UI card explaining it after you die.
  - Store and passes created by the AI too; ads made by the AI got 2.6% click rate but almost no players stayed.
- **Quote:** "Claude would just make models that don't look very good."

## 4. Duckable — "Can AI Make a VIRAL Roblox Game?"
- 383,784 views, Aug 2025. https://www.youtube.com/watch?v=Em5H7sNWN7I
- **Game:** "Fireworks Tycoon" (buy launchers, fireworks earn money, upgrades, rebirth). An experienced Roblox dev
  (3M-visit game) let an AI plugin write all code and did not touch it.
- **Problems and fixes:**
  - AI couldn't build parts, only code. Fix: he built placeholder models himself.
  - Code full of useless comments. Fix: asked it to remove them.
  - Vague prompt = plot system that didn't give players a plot. Fix: much more specific prompts ("talking to a baby").
  - Used Roblox methods that were already removed (out-of-date knowledge).
  - Asked for a one-line change and got 26 new lines that broke the feature.
  - Long loops of waiting several minutes, testing, finding new bugs; the fireworks system took 3 hours.
  - The AI tool crashed; a restart fixed it.
  - Rebirth broke the game: frame rate fell from about 100 to 18 because the code kept tracking fireworks that were
    already deleted (a memory leak that would crash servers). He took the code back from the AI.
  - Conclusion: AI can make a game that might go viral, but not a good one by itself.
- **Quote:** "AI is a tool, not a teacher."

## 5. Dumble — "Can AI Make A Viral Roblox Game In 24 Hours"
- 353,512 views, Oct 2026. https://www.youtube.com/watch?v=b715CMdnbSI
- **Game:** "Don't Drop the Balloon", a party game (keep the balloon up, parkour around furniture, abilities,
  crates, quests, spin wheel). Claude agents plus ChatGPT, 16 hours of work.
- **Problems and fixes:**
  - First build had no way to start a game. Cause: the Play button was assigned to a different AI and fell between
    the two. Fix: read the full change log, then fixed it.
  - He sat idle while the AI worked. Fix: ran parallel helper agents (one researched how similar games make money,
    one made models, one reused his old assets).
  - Models looked bad. Fix: connected Claude to Blender; big quality jump.
  - Borrowed the UI layout of two big hits as a structure for his own UI.
  - Controlling the balloon would be too hard on a phone. Planned an auto-aim mode.
  - Bots too strong; players could spam hits. Fix: nerfed bots, added anti-spam.
  - Furniture map got in the way of the actual goal (keeping the balloon up). Fix: rebuilt the map system.
  - Friends on Discord found a big pile of bugs while he ate. Fix: fixed them all.
  - The agent he left to fix things overnight was waiting for his approval, so nothing got done and the first ad
    players met a broken build.
  - Tutorial: new players choose "tutorial" or "jump in", and both make them do something at once.
  - Paid spin wheel needed odds shown, or the game risks a ban.
- **Quote:** "the game people tried to play was an unfinished mess."

## 6. Potter — "Fable 5.2 Built A Viral Roblox Game In 7 Days..."
- 156,433 views, Nov 2026. https://www.youtube.com/watch?v=U72i4MhDiKc
- **Game:** "Farm a Million Animals", a merge-farming tycoon on a mountain. Claude (Fable for code, cheaper Opus for UI).
- **Problems and fixes:**
  - Didn't trust the AI to pick the game idea; picked it himself by studying a group of successful games.
  - Spent all of day 1 on a clean, well-labeled map before any gameplay.
  - UI: made a "UI kit" (the whole UI drawn as a mock-up), changed it until he loved it, then had the AI port it to
    Roblox. Says it gives much cleaner UI.
  - Broken meshes and spots where you fall through the map. Fix: helper agents checked meshes and map collision.
  - Economy and time-to-first-rebirth unclear. Fix: playtests with friends, then on an alt account with no game passes,
    like a real new player. Found the first rebirth came too slow.
  - Onboarding: an intro cutscene flies over a finished farm to show the goal, then a hands-on tutorial.
  - A claim popup should close itself; players should be reminded to upgrade if they forget.
  - Note: he designed a "progress wall" to push crate purchases. That goes against our "nothing is locked" rule; don't copy.
- **Quote:** "onboarding is one of the most important things in any Roblox game."

## 7. AI PILLED — "ChatGPT vs Claude Make A Viral Roblox Game"
- 376,482 views, Sep 2026. https://www.youtube.com/watch?v=elqpTtfFD40
- **Game:** "Chopped to Mog", a clicker with rank-ups, treadmills, NPC click-battles, ranked mode. GPT Astra and Claude Fable.
- **Problems and fixes:**
  - Map: had the AI draw 3 concept pictures first, picked one, then gave the picture to both AIs to build. One AI's
    lobby had paths that didn't connect and looked plain; the other's matched the picture.
  - Floating text over podiums overlapped when seen from far away. Fix: a prompt to fix text scaling.
  - Rank-ups sometimes made the character shorter instead of taller. Fix: checked each rank step by step.
  - Game felt flat. Fix: added an announcer voice ("rebirth ready", "3, 2, 1, go"), VFX on items, moving arrows on treadmills.
  - Store items: he created the products himself and gave the IDs to the AI to wire up.
  - Ranked matchmaking needs many players online at once; with few players it doesn't work well.
- **Quote:** "overall looks really bland" (his verdict on one AI's first lobby).
- Extra (transcript summary at sozai.app, view count not checked): in the same creator's snake game, popups overlapped,
  some buttons were empty, the kill feed covered buttons, panels had loose empty space, mobile controls were hard, new
  players didn't know how to start (fixed with a step-by-step tutorial), and paid random items needed odds shown.

## 8. Clydiie — "I Spent 12 Days Making a Game With Claude... I Almost Quit"
- 256,987 views, Nov 2026. https://www.youtube.com/watch?v=gxeMisB4J9E
- **Game:** a samurai combat game built three times (Godot, Unity, Unreal) by Claude Opus. Not Roblox, but the
  workflow lessons are the clearest of all.
- **Problems and fixes:**
  - Started with only capsules fighting, to make combat fun before any art.
  - Environment kept looking too simple no matter how many prompts. Fix: generated concept art first so the AI had a
    picture to aim for.
  - Combat felt light and arcade-like. Fix: more hit-stop, stronger camera shake, heavier impact sounds, better effects.
  - Fights hard to read. Fix: enemies flash a glint before attacking (blue = you can parry, red = you can't).
  - Empty spaces in the level. Fix: filled them, fixed collision, added a real sky; lighting (moonlight, fire, wet
    surfaces) was the biggest visual upgrade.
  - Unreal version was a nightmare: fixing one thing broke another; he almost quit. Fix: one change at a time, test,
    review, then the next.
  - Usage limits kept stopping work.
- **Quote:** "give the AI a picture to aim for, not just a description."

## 9. Indie Game Clinic — "The Hidden Cost of Vibe-Coding Games [Stream Highlight]"
- 191,022 views, Oct 2026. https://www.youtube.com/watch?v=5cbonpAgR5A
- **Game:** a viewer's AI-assisted strategy game, reviewed live by a game-design critic.
- **Problems found (and the critic's fixes):**
  - UI looks like a website or a stock-trading app, not a game: flat panels, plain text, everything spread over the
    screen, no clear place for anything. Fix: take ownership of the art direction; the UI must look like the game's world.
  - Too much information at once, no hierarchy of what matters now; some needed info missing.
  - Too many systems added too fast because the AI made adding them cheap; none of them feel good to use.
  - Actions (attack, build) don't feel like what they represent.
  - A simpler game shown earlier in the same stream onboarded him in minutes; this one never did.
  - Fix suggested: fewer, deeper systems; make each action feel good; slow down and think about whether it's good.
- **Quote:** "it does feel like I'm playing a spreadsheet."

## 10. Ropilot AI — "How I Made 2,000,000 Robux From an AI Game I Built in 24 Hours"
- 85,121 views, Nov 2026. https://www.youtube.com/watch?v=bPzJ4EZhqIQ (the AI tool's own channel: an ad, read with care)
- **Game:** "Draw Your Monster" (one player draws a monster and controls it, others survive).
- **Points and fixes:**
  - Copying a hit (type what you survive) had a weak spot: the AI-made objects didn't match what players typed. Fix:
    a twist (draw it) that keeps the idea fresh.
  - Map matched the theme because he attached a reference picture.
  - Mobile controls made from the start.
  - Every hit gives feedback: the monster flashes white and shakes, coins pop out, damage numbers show.
  - Every third round is a special round (two monsters) for variety.
  - Store buttons grab attention with moving light rays and a pulse.
  - Thumbnails made from a reference picture reached 5%+ click rate.
- **Quote:** "AI works better if you give it a reference."

---

## Lessons for our game

1. **Picture first, then build.** Before any area, creature or UI, make (or find) a concept image or reference
   screenshots and hand it to the builder. Text alone gives plain, generic results. (Clydiie, LanceyPoo, AI PILLED, tef, Ropilot)
2. **Never ship plain AI parts as the look.** Use generated meshes/materials and Creator Store assets; then run a
   separate "fidelity pass" whose only job is to find visual bugs. (LanceyPoo, Dumble, AI PILLED, Potter)
3. **Fidelity-pass checklist:** gaps between pieces (stairs, paths, docks), broken meshes, places you fall through,
   floating text overlapping at distance, things that grow the wrong way. (tef, AI PILLED, Potter)
4. **One change at a time, then test.** Big "fix everything" prompts break other things; small scoped changes with a
   test after each are faster in the end. Ask for the smallest diff. (Clydiie, Duckable)
5. **Play it as a brand-new player after every change.** Fresh save, no dev perks, no passes, on a phone-sized screen.
   Agents' own checks miss what a newcomer hits in 30 seconds. (Potter, tef, Dumble)
6. **Never put players in front of an unfinished build.** Real players (and the brothers) should only meet a
   build that passed the fresh-player test. (Dumble, tef)
7. **One owner per feature, end to end.** When UI and logic are split between two AIs, the glue (a Play button, a
   RemoteEvent) falls between them. The claim names who wires it, and the post lists what's connected. (Dumble)
8. **Unattended runs must really run.** An overnight agent that waits for an approval does nothing. Check at the start
   that nothing will block, and check the results afterwards. (Dumble)
9. **Check API freshness.** AIs use removed or old Roblox APIs. Call get_best_practices / the docs before writing
   engine code. (Duckable)
10. **Watch for leaks and lag.** Clean up destroyed objects, cap counts, and test with many players and objects for
    a long session (FPS 100 to 18 in Duckable's game). Phones first. (Duckable, AI PILLED)
11. **Simple beats detailed for kids.** A clear map where the goal is obvious beats a busy one; clutter that blocks
    the core action gets cut. (Cole, Dumble)
12. **Don't let AI speed bloat the game.** Adding systems is cheap for an AI; making them fun is not. Fewer, deeper
    systems; at most a few things on screen; clear hierarchy of what matters now. (Indie Game Clinic, Potter)
13. **UI must look like our world, not a web app.** Themed frames (wood, rope, buoys), big icons, few words; every
    popup has an X, claim popups close themselves, nothing overlaps buttons, no empty buttons. (Indie Game Clinic, tef, AI PILLED)
14. **Onboarding by doing, inside 10 seconds.** Show the goal first (a quick flyover of what your raft can become),
    then a hands-on first task; no reading. Measure time to the first reward. (Potter, Dumble, Cole)
15. **Juice every action.** Hit-stop, camera shake, flash, numbers, coins, a voice or sound for big moments. Players
    feel these more than features. (Clydiie, Ropilot, AI PILLED)
16. **Telegraph enemies and give bosses their own moves.** Coloured glint before an attack, one clear rule per monster
    (like our mimics), distinct boss move sets. (Clydiie, LanceyPoo, tef)
17. **Test multiplayer and mobile early, not last.** Crews of 4 must work from the first build; phone controls from
    day one; avoid features that need big player counts (like ranked queues). (tef, AI PILLED, Dumble, Ropilot)
18. **Balance through playtests, not guesses.** Bots or enemies too strong, a floor too hard without healing, slow first
    progress: all found only by playing. (tef, Dumble, Potter)
19. **Humans (and our design docs) keep the taste.** Don't let the AI pick the idea or copy one hit too closely; blend
    ideas into our own. Never copy "progress walls" that force purchases (against our "nothing is locked" rule);
    paid random items need odds shown. (Potter, tef, LanceyPoo, Duckable, Dumble)
20. **Ads don't save a weak start.** Every Roblox game here got clicks but few players stayed. The first 5 minutes
    matter more than the thumbnail. (all Roblox videos)

## Sources
- tef, "Building a Viral Roblox Game with AI [FULL PROCESS]": https://www.youtube.com/watch?v=OfObWnrucRY
- Cole, "I Made a Viral Roblox FPS Game With AI": https://www.youtube.com/watch?v=LcKyKd27L0U
- LanceyPoo, "I Tried Making a Viral Roblox Horror Game With AI": https://www.youtube.com/watch?v=H3jeT0IGUKw
- Duckable, "Can AI Make a VIRAL Roblox Game?": https://www.youtube.com/watch?v=Em5H7sNWN7I
- Dumble, "Can AI Make A Viral Roblox Game In 24 Hours": https://www.youtube.com/watch?v=b715CMdnbSI
- Potter, "Fable 5.2 Built A Viral Roblox Game In 7 Days...": https://www.youtube.com/watch?v=U72i4MhDiKc
- AI PILLED, "ChatGPT vs Claude Make A Viral Roblox Game": https://www.youtube.com/watch?v=elqpTtfFD40
- Clydiie, "I Spent 12 Days Making a Game With Claude... I Almost Quit": https://www.youtube.com/watch?v=gxeMisB4J9E
- Indie Game Clinic, "The Hidden Cost of Vibe-Coding Games [Stream Highlight]": https://www.youtube.com/watch?v=5cbonpAgR5A
- Ropilot AI, "How I Made 2,000,000 Robux From an AI Game I Built in 24 Hours": https://www.youtube.com/watch?v=bPzJ4EZhqIQ
- Extra transcript summaries (views not checked): https://sozai.app/transcript/gpt6-astra-vs-fable-viral-roblox-game/ ,
  https://sozai.app/transcript/viral-steal-egg-ripoff-claude/
