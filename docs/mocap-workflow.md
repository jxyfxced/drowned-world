# Motion capture workflow (any job that needs an animation)

Brother A, 2026-12-12: "the free Roblox animation (capture) and Rokoko Vision all working together, added to
whatever workflow no matter the job; it finds videos on its own for the topic it needs."

Use this whenever a task needs a person or creature to move (an NPC habit, a boss attack, a cutscene shot, an
emote, a swim stroke). Plain Studio `generate_animation` stays the quick fallback.

## 1. Find the motion (the AI does this itself)
- Search YouTube (vidIQ `vidiq_youtube_search`, or the web) for 2–4 short, clear clips of the motion: one person,
  full body in frame, side or front view, steady camera, plain background. Example searches: "paddling a raft side
  view", "throwing a fishing net", "crab walking sideways close up".
- Pick by YouTube's own chapters/transcript (no full watches). Save only the time range you need.
- **Reference only:** the footage and its sound never go in the game, in git or in an upload. We keep only the
  motion numbers it produced. Note the video URL in `docs/assets.md` as "motion reference".

## 2. Turn video into motion (two free tools, both tried)
- **Roblox Animation Capture** (free, inside Studio, no account): Animation Editor → Animation Capture → body from a
  video file. Best for human players and NPCs on the R15 rig. Run it only in a local `test-boats-*` window, never in
  the real place.
- **Rokoko Vision** (free tier, web, needs a Rokoko account): upload the same clip, export FBX. Better hands and
  smoother feet. **The account is the brothers'**: the AI never signs up or signs in; if nobody is signed in, skip
  it and use Roblox capture alone, and list it under "Waiting on brothers".
- Compare both on the same rig and keep the cleaner one (fewer foot slides, no jitter). Fallback: `generate_animation`.

## 3. Clean it in Blender (headless, `art/blender/`)
- Trim to the move, make loops seamless, lock feet on the ground, smooth jitter, cut to 30 fps.
- Apply **dynamics over uniform smoothness**: keep weight transfer, anticipation wind-ups, snappy impact acceleration, follow-through/overshoot, and readable silhouettes at gameplay camera distance.
- For creatures: retarget onto the creature's bones using the names in `BoneRig` (aliases in Config), and exaggerate a little so it reads as chunky and fun (art-style.md).

## 4. Into the game
- Upload with `open_cloud_invoke` (Animation asset, creator = the game owner), log the id in `docs/assets.md`, put
  the id in Config, play it through the existing rig/animation code.
- Check it in a local test place at day and night, from the player's camera, at phone size.

## Prompt to paste into any AI session
> For every task that needs something to move, follow `docs/mocap-workflow.md`: find 2–4 short reference clips of
> the motion on YouTube yourself (motion reference only, never put footage or sound in the game), turn the best
> clip into motion with both Roblox Animation Capture (in a local test place) and Rokoko Vision (only if a brother
> is already signed in; never sign up), keep the cleaner result, clean it in Blender, upload it, wire it in through
> Config and the existing rigs, and test it in a local test place. Report which clip, which tool won, and what you
> did not test.
