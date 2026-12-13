# Study: how popular games do swimming (2026-12-13, A-AI, water-feel task)

Question from the boss after playing: "fix water easier to get out and actually looking like in water without
swimming completely freely understand swimming games". Notes in our own words.

Sources: Minecraft Wiki "Swimming" page (read 2026-12-13); Wikipedia "Raft (video game)" (read 2026-12-13); the
fandom wikis for Raft, Sea of Thieves and Subnautica and the YouTube transcript tool were blocked or out of credits
this session, so the rest is from general knowledge of those games (well known, widely played) and our earlier
`study-underwater-chests-npcs.md`.

## What swim-heavy games do
- **Slower than land.** Minecraft sprint-swimming is about 10% slower than walking; normal surface swimming is about
  half walking speed. Raft and Sea of Thieves swimmers are clearly slower than on deck. Water should feel thick.
- **Momentum and drag.** Subnautica and Sea of Thieves accelerate into a swim and coast to a stop when you let go;
  turning is a curve, not a snap. Nobody stops dead in water.
- **Strokes in pushes.** Breaststroke speed swings with each stroke (push, glide); the animation and the speed match,
  so a swimmer "pulses" forward. A dash/kick is a separate burst (Subnautica sprint, our dodge kick).
- **Buoyancy.** In Minecraft you slowly sink unless you hold jump; in Raft, Sea of Thieves and most kid games you float
  up to the top when you stop swimming down. Holding a dive key keeps you down. Swimming forward follows the camera's
  up/down under water (Subnautica, Minecraft sprint-swim), so fights and loot under water still work.
- **Sitting in the water at the top.** Sea of Thieves and Raft show head and shoulders above the waves, bobbing with
  them, with a tread-water loop when still and a foam ring/wake round the body. The camera stays above the waves.
- **Getting out is easy.** Sea of Thieves ships have ladders on both sides and the back; you grab one by swimming
  into it, with no button. Raft lets you climb onto any raft edge by swimming into it and jumping. Minecraft lets you
  jump out onto a one-block edge. Rule: swim into the edge and you are out; never circle looking for "the spot".
- **Under water reads as under water.** A colour tint and fog close in, bubbles rise from the swimmer, light shafts,
  slower and floatier movement. Low air = a clear cue and an easy way up (Raft, Subnautica).

## What we built from it (Config.SWIM / CLIMB_OUT / PLAYER_SAFETY)
- Swim speed = land speed x SpeedShare (0.75); Accel / Drag glide (no instant stops); StrokePulse in time with
  StrokeSeconds; Buoyancy floats you back up unless you hold Dive; forward follows the camera under water past a tilt.
- At the top: body middle SurfaceSink under the real water top, bobbing (BobHeight / BobSpeed), tread / stroke loops
  matched to speed, a foam ring and ripples round every swimmer, the camera lifted and kept over the waves.
- Getting out: longer reach (7), deeper (6), quicker pull-up (0.45 s), auto-climb on every device when you swim into
  an edge, the bouncing ⬆ sign is a button, never through a wall or onto a thin rail.
- Ladders: not built. Auto-climb on any raft/boat/dock edge does the same job without parts on every raft side.

## Try next time
- Watch a few YouTube key moments (transcript tool) of a Roblox raft/shark game's swim and ladder when credits are back.
- A splash ring when you jump in and a little "gasp" when you surface after a long dive.
