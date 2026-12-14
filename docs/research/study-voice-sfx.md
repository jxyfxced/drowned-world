# Study: human, cinematic voices (ElevenLabs) and better sound effects for our niche

A-AI, 2026-12-13, branch `a/sound-study`. The boss: "some still sound like robot find out how to make eleven labs
voices more human and cinematic high quality clear etc and sfx for my niche too".
Research and a plan only: nothing was generated on ElevenLabs (the boss's account has ~10k credits). In our own words;
sources at the end.

## 0. The short answer

- **Why it sounds robotic now:** every voice you hear in the game today is still **Roblox text-to-speech**
  (`Config.VOICES`, Voice.luau). Not one ElevenLabs take is wired in: every `Config.CINEMA.Voice` slot is empty. TTS
  can't breathe, whisper, shout or cry, so Mom's radio, Grandpa Joe's "RUN!" and the bosses all come out flat. Enemy
  groans are TTS too: a voice pitched down 9 semitones at 0.7 speed is the clearest "robot" sound in the game.
- **The 10 ElevenLabs test takes** a brother made on 2026-12-12 (`Documents\SunnyBayVoices\test\*.mp3`, 2 takes each
  of 5 lines) aren't uploaded. Measured: 4 of the 5 lines run **20–80 % longer than their shot** (the cut would chop
  them), and their loudness varies by **21 dB** (mom_radio is −31 / −35 LUFS, so it would sound thin and far away).
- **What makes ElevenLabs sound human:** use the expressive model (**Eleven v3**, or **v4** if the account has it: the
  newest, "most emotive" model), keep stability low ("Natural", or "Creative" for screams), pick an **acting voice from
  the Voice Library** (not a narrator), write the line like a script with **audio tags** (`[sighs]`, `[whispers]`,
  `[voice breaking]`), ellipses and broken-off words, make **2–3 takes and keep the best**, then trim, level to
  **−16 LUFS** and upload as **48 kHz mono WAV**.
- **In the game:** a recorded take today skips the voice chain. **Mom's radio would play clean, not as a radio**, and
  the **music doesn't dip** under it. Fix both when the takes go in (section 3).
- **SFX:** fights reuse one body-hit sound for everything, the boss roar is a dog growl slowed down, and the raft creak
  is a door. ElevenLabs SFX v3 is good for short signature sounds (hits, roars, groans, creaks), and one generation can
  hold 3–4 variations you slice apart. Long loops (sea, rain) are cheaper as free Creator Store audio.
- **First batch cost:** 10 voice lines (15 takes with the gender versions) = **1,193 credits per pass** (~2,400 with 2
  takes each) + 10 sfx ≈ **1,320 credits**. **The before/after test of one line (mom_radio) = 220 credits a take**
  (660 for 3 takes).

## 1. Inventory: every voice line in the game now

### 1a. What plays today (all Roblox TTS through Voice.luau)
| Who | Config cast | Engine voice, pitch, speed, chain | Robot risk |
|---|---|---|---|
| Narrator F/M/N | `VOICES.Narrator_*` | UK woman / UK man / host, 0 / −1 / 0, 0.95, Clean | medium (calm reading is what TTS does best) |
| You (the kid) F/M/N | `Player_*` | US woman / US man / host **pitched up 3–4 st** | high (pitch-shifted grown-up = chipmunk) |
| Mom (radio, daily calls) | `Mom` | UK woman −1, 0.92, Radio | **very high** (the emotional heart of the story) |
| Mom in person (opening) | `MomHome` | UK woman −1, 0.95, Outdoor | **very high** (screams, running, crying) |
| Juno, News, Alert | `Juno`, `News`, `Alert` | US woman / US man / retro robot, Radio | low for Alert (it is supposed to be a robot), medium for Juno/News |
| Captain Lou, Old Gus, Rex, Townsfolk | `Lou` … | AU man −3 / UK man −5 / US man −3 | high (a Gulf-coast drawl done by an Australian TTS voice) |
| Talkers, traders, warners (9) | `Talk_*` | engine voices 1–8, pitch −6..+1, Outdoor | high (heard often: repetition makes TTS obvious) |
| Rescued helpers (6) | `Helper_*` | engine voices, Outdoor | high (heard every rescue) |
| Bosses (10) | `Boss_*` | engine voices pitched −8..+4, Boss / BossRadio | high, partly hidden by the PA/radio sound |
| Enemies (6) | `Enemy_*` via `Voice.Grunt` | TTS words pitched −9..+11 at 0.7–1.7 speed | **very high**: groans and chitters made of TTS words |

### 1b. Recorded-take slots (empty) and their scripts
- Opening film: `Config.CINEMA.Voice` ids `mo_hi, mom_dinner, phone_alert, joe_run, you_mom_F/M/N, mom_run, mom_hand,
  mom_goback_F/M/N, mom_radio, lou_raft` + efforts `you_quake_grunt_*`, `you_surface_gasp_*`. Script, emotion and target
  length per line: `docs/voice-lines-opening.md`.
- People on the way: about 60 ids (`gt_*`, `tk_*`, `tr_*`, `wn_*`; helper lines `<id>_<helper>`), script:
  `docs/voice-lines-goal.md`.
- Nothing about voices in `docs/assets.md` beyond "ids go in `Config.CINEMA.Voice`". `pending.txt` (SunnyBayUploads)
  has no audio, only models and animations.

### 1c. ElevenLabs test takes on disk (brother, 2026-12-12; not in the game)
`C:\Users\glory\Documents\SunnyBayVoices\test\` (mono 44.1 kHz mp3, re-saved through ffmpeg, so the voice name, model
and settings weren't kept: **log them next time**, section 5f). Measured with ffmpeg (EBU R128):

| Take | Length | Shot allows | Loudness | Peak | Verdict |
|---|---|---|---|---|---|
| mo_hi 1 / 2 | 5.6 / 6.3 s | 4.5 s | −20.1 / −22.2 LUFS | −2.2 / −3.7 | too long: the joke gets cut |
| joe_run 1 / 2 | 4.8 / 5.5 s | 3.2 s | −14.4 / −19.5 | −0.6 / −1.2 | too long; take 1 is near clipping |
| lou_raft 1 / 2 | 5.6 / 7.2 s | 5.0 s | −15.7 / −19.4 | −1.6 / −3.3 | too long; flat range (LRA 2–3 LU = monotone) |
| mom_radio 1 / 2 | 16.3 / 17.5 s | 9.5 s | **−31.2 / −35.2** | −10 / −19 | made from the old, longer text; far too quiet |
| phone_alert 1 / 2 | 4.6 / 5.0 s | 3.4 s | −16.5 / −17.1 | −1.1 | fine as a robot, a bit long |

Monotone check: a loudness range (LRA) of 1–3 LU over a whole line means the voice barely rises or falls. lou_raft,
mo_hi and mom_radio take 2 sit there. joe_run (9–12 LU) has the most life.

### 1d. The worst 10 to redo first (ranked: how often it's heard × how much emotion TTS can't do)
1. **mom_radio**: the story's hook, every player hears it; TTS on top of a test take that is too long and quiet.
2. **mom_goback_F/M/N**: Mom screaming from the rescue boat; TTS can't scream.
3. **joe_run**: a whispered prayer, then "RUN!"; TTS reads both at the same level.
4. **mom_run**: breathless and running, cut off mid-word.
5. **mom_hand**: straining over the gate, cut off by the wave.
6. **lou_raft**: tired sigh, then kind; TTS uses an Australian voice for a Gulf shrimper.
7. **mo_hi**: the first friendly voice of the game; sets the tone (warm, Southern, a laugh).
8. **gt_mom_90**: Mom's scared day-90 call ("almost a whisper").
9. **gt_end_mom_F/M/N**: the ending payoff, laughing and crying at once.
10. **tk_tasha_2**: a mother looking for her boys, voice catching; heard by everyone at the pier.

Not in the top 10: **phone_alert** (a flat robot is right for it), narrator lines (calm reading is where TTS is
least bad), kid lines (see 2c: kid voices need care). **Enemy groans** go in the sfx batch (2e), not TTS.

## 2. Research: making ElevenLabs sound human and cinematic

### 2a. Model
- **Eleven v4** (`eleven_v4`) is the newest model, built for "character voiceovers, emotional dialogue". It handles
  audio tags better than v3. It has **no Style and no Speed setting**, Voice Design voices may be less expressive on
  it, and SSML breaks don't work. Use it if the account offers it; test on the before/after line first.
- **Eleven v3** (`eleven_v3`): the expressive model with audio tags; 5,000 characters a request. Best fallback for
  acted lines.
- **Multilingual v2**: stable and natural for long narration, but it reads emotion from the words only (no tags). It's
  fine for Juno/News/narrator, and it's what makes "nice but flat" takes.
- **Flash v2.5 / Turbo**: half price, made for real-time agents; flatter. Not for story lines.
- **Cost:** v4, v3 and Multilingual v2 all cost **1 credit per character** of input text (tags and spaces count);
  Flash costs 0.5.

### 2b. Settings
- **Stability** matters most on v3. **Creative** (low) gives the most emotion but can go strange (wrong words, odd
  laughs). **Natural** (middle) keeps the voice itself while still following tags. **Robust** (high) is steady like
  v2 but mostly ignores tags. Our pick: **Natural for most lines, Creative for screams, crying and laughing**, Robust
  only for the phone alert / Juno's official voice. On the slider: Natural ≈ 0.5, Creative ≈ 0.0–0.3.
- **Similarity** ~0.75 (higher follows the source voice closely but can sound stiffer; on v4 the docs say high
  similarity can cut naturalness).
- **Style exaggeration** (v2 only): 0–0.3; higher adds drama but costs stability. **Speaker boost** (v2): on.
- **Speed** 0.7–1.2 (v3/v2; not on v4). Don't go past 1.1: quality drops. Make a line fit its shot by **shortening
  the text** instead (the test takes ran long because the text was long).

### 2c. Voice choice
- Pick from the **Voice Library**, use case **"Characters & Animation"** or **"Narrative & Story"**, accent filter
  American → Southern, the right age. A voice whose sample already contains the delivery we want (crying, shouting,
  whispering) does that delivery more reliably. A calm audiobook narrator won't scream well.
- **One fixed voice per character, for good** (log the voice id in `docs/assets.md`), so Mom sounds like the same Mom
  in the opening and on day 99.
- Voice Design (a voice made from a text description) works, but on v4 it can be less expressive than a library voice.
- **Kids:** pitch-shifting a grown-up voice gives a chipmunk. Use a library voice labelled young/teen, or keep "you"
  to breaths and efforts (the efforts already fall back to Creator Store breath sounds). Check ElevenLabs' rules on
  child-like voices before designing one.

### 2d. Writing text for acting (what makes it "not robot")
- **Tags in square brackets** before or inside the line: emotions `[tired]` `[scared]` `[excited]` `[sarcastic]`,
  sounds `[sighs]` `[exhales]` `[laughs]` `[gasps]` `[crying]` `[whispers]` `[shouting]`, delivery `[voice breaking]`
  `[under his breath]` `[quietly]`. At most **two tags in a row**. Tags must match the words and the voice (a playful
  tag on a sad line confuses it). No stage directions as tags (`[runs to the gate]` gets read or ignored).
- **Ellipses (...)** for pauses and weight, **a dash** for a cut-off word ("Don—"), **CAPS** on one word for stress
  ("RUN!"). Short sentences, real speech: "gettin'", "ain't", "oughta".
- **Context helps v3:** very short prompts are less consistent. Generate a character's lines **in one request**
  (Mom's three film lines together, split by blank lines) and slice them apart: same voice, same mood, same price.
- **Pauses longer than ~1 s:** generate two clips and join them with silence in an editor (Audacity, free), e.g.
  lou_raft's 2 s gap for the throw. That's exact and cheaper than retrying.
- Keep the breath before a line (it sells it); cut long silences after.

### 2e. Takes
- Each regeneration costs the full characters again. Plan **2 takes for a normal line, 3 for the big emotional ones**,
  then pick by ear: right emotion first, then clean words, then length. If both takes miss, change the text or tag,
  not only the seed: same text + same settings tends to give the same mistake.

### 2f. Export and Roblox
- **ElevenLabs output:** default `mp3_44100_128`; WAV 48 kHz on higher plans. Pick the best the plan allows.
- **Clean-up before upload** (ffmpeg, free; one line per take):
  `ffmpeg -i take.mp3 -af "silenceremove=start_periods=1:start_threshold=-50dB,areverse,silenceremove=start_periods=1:start_threshold=-50dB,areverse,adelay=100,apad=pad_dur=0.1,highpass=f=80,loudnorm=I=-16:TP=-1.5:LRA=11" -ar 48000 -ac 1 take.wav`
  This trims silence (keeps 0.1 s each end), cuts rumble, levels to **−16 LUFS** with peaks under **−1.5 dBTP** (no
  clipping), mono 48 kHz. Why −16: game loudness guides use −24 LUFS for consoles and −16 to −18 for portable devices.
  Most of our players are on phones.
- **Roblox audio upload:** .mp3 / .ogg / .wav / .flac, **up to 7 minutes and 20 MB**, 48 kHz or lower, mono or
  stereo; **100 uploads per 30 days unverified, 2,000 ID-verified**. Roblox re-encodes every upload (it doesn't
  publish the bitrate) and doesn't level loudness for us, so **upload the leveled WAV**: it survives the re-encode
  best, and the in-game level stays even.

### 2g. Not done
- YouTube key moments (vidIQ transcripts) were skipped to save credits. ElevenLabs' own docs covered the questions.

## 3. In-game mix: what the code does now and what to change

**Now** (read-only check of Voice.luau, CineSound.luau, AudioMix.client, Audio.luau, GoalTalk.client):
- TTS lines: Audio API chain `AudioTextToSpeech → AudioEqualizer (mud cut, air lift) → AudioCompressor (−20 dB, 4:1)
  → [AudioDistortion + band-pass for radio] → [AudioReverb] → AudioFader`, 3D through an `AudioEmitter` on the
  speaker. Music, ambience and sfx dip by an EQ gain on each SoundGroup (`VOICE_DUCK`: music −8 dB).
- Recorded takes: `CineSound.Line`: `AudioPlayer` → a light reverb (or a 3D emitter) → out. **No EQ, no compressor,
  no radio band-pass, no duck.** `Voice.IsSpeaking()` stays false while a take plays, so the film's own dialogue dip
  (`CINE_OPENING.Sound.DuckUnderLine`) doesn't run either.

**Recommendations** (code, after voices-1 has merged its Voice.luau changes):
1. **Radio takes through the radio sound:** `CineSound.Line(id, at, { radio = true })` wires the take through an
   `AudioFilter` high-pass 350 Hz + `AudioFilter` low-pass 3.2 kHz + `AudioDistortion` 0.12, with a radio static bed
   under it (`RadioStatic`). Mom's, Lou's and Juno's radio lines are recorded dry and get this. The opening's
   `mom_radio` take would otherwise sound like Mom is standing next to you.
2. **Duck under recorded takes too:** export a small `Voice.Duck(on)` (or make `IsSpeaking()` true while
   `CineSound.Line` plays) so the music dips −8 dB and the sea −5 dB under every spoken line. Better still on the new
   Audio API: an `AudioCompressor` on the music bus with the voice wired into its **"Sidechain"** pin (Roblox's own
   sidechain sample). Then the music dips exactly as much as the voice is loud, and comes back between words.
3. **Level:** with takes at −16 LUFS, leave `CINEMA.VoiceVolume = 1`; voices should sit about 6–8 dB above the music
   (music group 0.45, track ~0.3–0.4 = about −20 dB under a voice: right for speech you must understand).
4. **3D falloff for people:** full volume to ~15 studs, half at ~45, silent at ~100 (`VOICE_3D` already close). For
   film lines, `CINE_OPENING.Sound.Falloff` drops to 0.3 at 60 studs; fine for crowd shouts, but a camera far from
   the speaker makes key lines too quiet. Play story-critical lines 2D (no `at`) or with a closer emitter.
5. **Room:** keep a short reverb outdoors (decay 0.4–0.6 s, wet −24 dB) so voices sit in the world. Bosses on a PA get
   the BossRadio chain plus a slap echo (`AudioEcho`, 120 ms, −12 dB) for a stadium/mall speaker feel.
6. **Emergency alert:** the band-pass plus a hard, loud level (it should cut through), and the real phone-alert
   tone in front of it.

## 4. SFX for our niche (sea survival, flooded Gulf town)

Benchmarks (from our study notes on 99 Nights; 100 Days at Sea is the same genre): constant low ambience that changes
by place and time (forest hum by day, near silence and single far sounds at night), chunky exaggerated hits with a
clear "it landed" sound, a different sound per material, and creature sounds you hear **before** you see the creature.

### 4a. What the game has (Config.AUDIO_SFX / AUDIO_AMBIENCE / FOOTSTEPS) and how strong it is
| Area | Now | Grade |
|---|---|---|
| Water / waves | `Sea` = PSE "Water Lap Small Waves 1" (one loop), `Surf` heavy surf on storms, `Splash` 2 takes | OK, but one small loop for a whole ocean; no slap of water on the raft |
| Raft / boat | `Creak` = **a wood door creak**, `BoatBoost` = an airy whoosh, Engine | **weak** |
| Wood / scrap | Hammer ×4, Board, Craft saw ×2, Chop ×4, WoodBreak, Shred = a nose-hair trimmer slowed | good (Shred is odd but fine) |
| Fire | FireLog + FireWhoosh one-shots | OK; no crackle loop by the fire |
| Storm / weather | Rain, Thunder distant, `Bolt` = **a synth lightning crack** | Bolt **weak** (sounds like a laser) |
| Creatures | Groan (community zombie), Hiss (snake), Growl (dog), Squeak, CrabClick; **enemy voices are TTS** | **weak**: TTS groans, borrowed animal sounds |
| Bosses | `BossRoar` = PSE giant crab roar (good) but `BossRoar` is **defined twice** (the dog growl at 0.55 comes first; the later crab one wins), `BossImpact` = earthquake rumble sped up | mixed |
| Night dread | crickets + "Cavernous Winds" | OK, but nothing happens: no far sounds |
| Fights | `Hit` = one "Body Hits 8" for every hit (`HitBig` = the same, slower), swings = PSE swooshes, HitFlesh/Shell/Wood/Metal per material, finisher, dodge | hits **weak** (the boss: fights need better sfx); material sounds fine |
| UI | Roblox's own UI pack (click, hover, pop, whoosh) | good |
| Footsteps | wood ×4, metal, stone, sand, soft, water ×3 (community) | OK; no **wet** steps on a soaked deck |
| Breathing / grunts | PSE "Video Game Effects" grunts, gasp, yawn, exhale | OK for grown-ups; nothing kid-sized |

### 4b. ElevenLabs sound effects: what works
- Model **SFX v3** (`eleven_text_to_sound_v3`); v2 is retired on 2027-03-01. 0.1–30 s per generation; **looping** mode
  for ambience; MP3 for everything, WAV 48 kHz for one-shots.
- **Cost:** 40 credits per second when the length is set (current docs). Older help pages say 100 credits per
  generation with automatic length. **Always set the length** so the cost is known.
- **Prompt influence** (default 0.3): 0.3 for natural variety; **0.5–0.7 for game one-shots** that must be exactly
  what you asked.
- **Prompts that work:** say the **action + material + setting + feel**, in sound-design words: "impact", "whoosh",
  "one-shot", "foley", "close-mic", "dry, no reverb", "punchy", "game". Describe a sequence in order ("a whoosh, then
  a wet thud"). Exact counts aren't reliable ("4 hits" may give 3), so ask for "several, spaced apart" and slice.
- **Variations for the price of one:** ask for "four different ... spaced apart" in a 2–3 s clip, then cut it into 4
  one-shots (Audacity or ffmpeg `silencedetect`). The game already picks a random take from `Ids`.
- **Layering:** a big hit = a short transient (crack/snap) + a body (thud) + a tail (splash/debris). Make the layers
  separately, or reuse a Creator Store transient and generate only the body. Bosses: roar + a low rumble layer.
- Record **dry**: the game adds reverb, 3D and the underwater muffle.

### 4c. Free Creator Store audio (the cheaper route for long sounds)
Roblox licenses the **Pro Sound Effects** and **APM** libraries for every game (most of our ids already are). In
Studio's Creator Store → Audio, search by words ("ocean waves boat", "wood creak ship", "rain heavy roof", "campfire
crackle") and filter Sound Effects, length. Rule for us: **loops longer than ~10 s come from the Creator Store** (a
30 s ElevenLabs loop costs ~1,200 credits); **ElevenLabs only for short signature sounds the libraries don't have**
(our creatures, bosses, a soggy groan, a kid-sized gasp).

## 5. The plan

### 5a. Voice settings (every line)
- Model **Eleven v4** if the account has it; otherwise **Eleven v3**. Same model for the whole cast.
- Stability **Natural**; **Creative** for mom_goback, joe_run's shout and gt_end_mom. Similarity 0.75. (v2 only: style
  0.2, speaker boost on.) Speed 1.0 (fit length by text).
- One Voice Library voice per character (Mom: warm Southern woman 30s–40s; Joe: old gravelly Southern man; Lou: rough
  older Southern man; Mo: big warm Southern man 50s; Tasha: soft Southern woman 30s). Preview each candidate on
  `mom_radio`-style text before choosing.
- Generate a character's lines together, 2 takes (3 for 1, 2, 9), pick by ear, clean with the ffmpeg line (2f),
  upload WAV, put the id in `Config.CINEMA.Voice[<id>]`, log voice, model, settings and asset id in `docs/assets.md`.

### 5b. First voice batch (the worst 10), text with tags
| # | id | text | settings | chars |
|---|---|---|---|---|
| 1 | mom_radio | `[tired, close to the mic] ...It's me again. [sighs] Day three sixty-five. I still have your blue blanket. [quietly] Last boats go in a hundred days... [voice breaking] I'm not leaving without you. [exhales] ...Come east.` | Natural | 220 |
| 2 | mom_goback_F / _M / _N | `[screaming, desperate] No- NO! Turn around! My girl's out there!` (boy's / baby's) | Creative | 64+63+64 |
| 3 | joe_run | `[whispers] ...Lord. ...That ain't right. [panicked, shouting] Kid! RUN!` | Creative | 71 |
| 4 | mom_run | `[breathless, running] Baby! Don't look back! Don't-` | Natural | 51 |
| 5 | mom_hand | `[straining, out of breath] Take my hand! I got you-` | Natural | 51 |
| 6 | lou_raft (2 clips, joined with 2 s silence) | `[sighs] ...Ah, shoot, Lou.` + `[softly, kind] She's been callin' every night, kid. Somebody oughta answer.` | Natural | 26+75 |
| 7 | mo_hi (tightened to fit 4.5 s) | `[warm chuckle] There's my favorite customer. Peach is back... [whispers] don't tell your mama.` | Natural | 94 |
| 8 | gt_mom_90 | `[quiet, scared] Ten days. [voice shaking] Please hurry... [whispers] I watch the water every morning.` | Natural | 101 |
| 9 | gt_end_mom_F / _M / _N | `[gasps] There you are... [laughing and crying] There you are, my girl!` (boy / baby) | Creative | 70+69+70 |
| 10 | tk_tasha_2 | `[softly, hopeful] If you see two boys in red life vests... [voice catching] tell 'em Mama's on the pier.` | Natural | 104 |

Total **1,193 characters = 1,193 credits per pass** (v4/v3/v2: 1 credit per character). With 2 takes: **~2,390**.
With 3 takes on lines 1, 2 and 9 and 2 on the rest: **~2,970**. (The test-take scripts: `mo_hi` lost "Don't tell
your mama I gave you extra" → "don't tell your mama" so it fits 4.5 s; update the caption in Cutscenes only if it
quotes the cut words.)

### 5c. First sfx batch (the weakest 10), prompts
All SFX v3, length set, prompt influence 0.5 unless noted, "dry, no reverb, game sound effect" added to every prompt.
| # | replaces (Config) | prompt | length | credits |
|---|---|---|---|---|
| 1 | `Hit` / `HitBig` (every melee hit) | "Four different punchy cartoon melee hits, a wooden oar smacking a wet rubbery sea creature, solid thwack with a tiny water splat, spaced apart" (slice into 4) | 2.5 s | 100 |
| 2 | swing miss (new `Whiff`) | "Four fast light whooshes of a wooden plank swung through empty air, close, no impact, spaced apart" (slice) | 2 s | 80 |
| 3 | `HitFinisher` / `BossSlam` | "Huge crunchy impact, a heavy wooden mallet slams a hard crab shell, deep thump, shell crack, small debris" | 1 s ×2 takes | 80 |
| 4 | `Enemy_Soggy` TTS groans | "Three slow wet gurgling groans from a soggy waterlogged swamp creature, throaty and bubbly, spooky but cartoonish, not gory, spaced apart" (slice; prompt influence 0.6) | 5 s | 200 |
| 5 | `Enemy_Deepling` TTS gurgles | "Three short squeaky wet gurgles and chirps from a small angry fish creature, cartoonish, spaced apart" (slice) | 3 s | 120 |
| 6 | the old dog-growl `BossRoar` entry + boss phase roar | "Giant hermit crab monster roar, deep rumbling bellow with clicking mandibles and splashing water, cinematic game boss, not scary for kids" | 2.5 s ×2 takes | 200 |
| 7 | `Creak` (raft) | "Old wooden raft planks creaking and a rope straining as a slow ocean swell lifts it, close-mic" | 3 s | 120 |
| 8 | night dread (new `NightFar`, rare one-shot) | "A distant low groan from something huge under deep dark water, far away, eerie, soft echo over a calm sea at night" | 4 s | 160 |
| 9 | wet footsteps (new FOOTSTEPS set `Wet`) | "Four single bare footsteps on soaked wooden deck planks, squelchy wet slap, close, spaced apart" (slice) | 2.5 s | 100 |
| 10 | `Bolt` (storm strike) | "Close lightning strike over the open sea, sharp crack then rolling thunder, rain hiss" | 4 s | 160 |

Total **~1,320 credits** (at 40 credits/s; less if the account bills at the older help-center rate). The sea loop,
fire crackle loop and heavy rain stay on free Creator Store audio (4c). Fix now for free: delete the first, dog-growl
`BossRoar` line in `AUDIO_SFX` (the later crab roar already wins; the duplicate only confuses).

### 5d. Whole first batch
Voices ~2,390 (2 takes) + sfx ~1,320 = **~3,700 credits**, about a third of the account. That leaves room for the
rest of the opening film and a second pass on the lines that miss.

### 5e. Before/after test for the boss (ONE line)
- **Line:** `mom_radio`, Mom on Juno's radio, the opening film's last beat (Config id `CINEMA.Voice.mom_radio`, now
  `""`). Today it plays as Roblox TTS: `Config.VOICES.Mom` = engine voice 2 (UK woman), pitch −1, speed 0.92, Radio
  chain.
- **"Before" files:** the TTS in game (opening film, last radio shot), and the brother's ElevenLabs test take
  `C:\Users\glory\Documents\SunnyBayVoices\test\mom_radio_take1.mp3` (16.3 s, −31 LUFS: the old text, flat and quiet).
- **"After":** the text in 5b row 1 (220 characters), Eleven v4 (or v3), stability Natural, similarity 0.75, a warm
  Southern woman from the Voice Library, generated dry; cleaned with the ffmpeg line (2f) to −16 LUFS.
- **Cost:** **220 credits a take; 660 for 3 takes** to pick from.
- **To hear it in the game:** upload the WAV, set `CINEMA.Voice.mom_radio`, and add the radio routing (section 3,
  item 1) first, or it plays clean. For a quick ear test, play the two files side by side.

### 5f. Keep a record (so we never lose the settings again)
For every take, one row in `docs/assets.md`: id, character, ElevenLabs voice name + voice id, model, stability /
similarity, the exact text with tags, take picked, asset id. Save the original ElevenLabs file name (it holds the
voice name); don't re-save through other tools before logging.

### 5g. Who does what
- **A brother (sign-in, credits):** generate the takes on ElevenLabs (we never sign in or spend credits) and drop them
  in `Documents\SunnyBayVoices\batch1\`.
- **A-AI after that:** clean, upload, wire `CINEMA.Voice`, add the radio routing + duck (section 3), slice and wire
  the sfx, log assets, test build.

## Sources
- ElevenLabs, Models overview: https://elevenlabs.io/docs/overview/models
- ElevenLabs, Eleven v4: https://elevenlabs.io/docs/overview/capabilities/text-to-speech/eleven-v4 and https://elevenlabs.io/v4
- ElevenLabs, Prompting Eleven v3 / best practices: https://elevenlabs.io/docs/best-practices/prompting/eleven-v3
- ElevenLabs, Controls (speed, pauses, pronunciation): https://elevenlabs.io/docs/best-practices/prompting/controls
- ElevenLabs, v3 audio tags blog: https://elevenlabs.io/blog/v3-audiotags
- ElevenLabs, Sound effects: https://elevenlabs.io/docs/capabilities/sound-effects ; API reference (prompt_influence default 0.3): https://elevenlabs.io/docs/api-reference/text-to-sound-effects/convert ; cost help page: https://elevenlabs.io/docs/help-center/product/content-production/sound-effects/how-much-does-it-cost-to-generate-sound-effects
- ElevenLabs, API pricing ($ per 1K characters, characters per plan): https://elevenlabs.io/pricing/api
- Roblox, Audio assets (formats, 7 min, 20 MB, 48 kHz, monthly limits): https://create.roblox.com/docs/audio/assets
- Roblox, AudioCompressor (sidechain sample): https://create.roblox.com/docs/reference/engine/classes/AudioCompressor
- Game loudness targets (Sony ASWG-R001 −24 / −18 LKFS, −1 dBTP; GANG IESD mobile −16 LUFS): https://audiokinetic.com/en/mastering-a-game-with-wwise-part1 , https://www.audiogang.org/wp-content/uploads/2015/04/IESD-Mix-Ref-Levels-v03.02.pdf
- Measurements of the test takes: ffmpeg 9.0.2 `ebur128` + `silencedetect` on this PC, 2026-12-13.
