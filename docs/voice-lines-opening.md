# Voice lines: the opening film ("The Day the Sea Came Up")

Recorded takes (ElevenLabs) for every spoken line of the opening, in film order. Upload each take as a Roblox audio
asset and put its id in `src/shared/Config.luau` → `CINEMA.Voice[<id>] = "rbxassetid://..."`. A line with no id yet
is spoken by the built-in text-to-speech, so the film works either way.

- **Gender variant**: the player's avatar picks the take. `_F` = girl, `_M` = boy, `_N` = neutral kid (when the game
  can't tell). Lines without a variant have one take.
- **Target length** = the most seconds the line can last before the shot cuts. Shorter is fine; longer gets cut off.
- Record dry (no music, no reverb, no radio filter). The game adds the place's reverb, the 3D position, the radio
  sound for the radio line, and the underwater muffle itself.
- Leave about 0.1 s of silence at the start and end. Keep the breath before a line in the take: it makes it feel real.
- Kids' game: scared and urgent is right; no screaming in pain, nothing gory.

## Cast (who the voices are)
| Character | Who they are | Voice |
|---|---|---|
| You (the player) | about 10 years old | girl / boy / neutral kid, natural, not cartoony |
| Mom | your mom, about 35, warm | a warm Southern mom: a little tired, then scared for you |
| Mo | runs the ice cream shop, 50s | big friendly laugh in the voice, Gulf-coast Southern |
| Grandpa Joe | old fisherman, 70s | gravelly Gulf-coast Southern, slow, then sharp with fear |
| Phone | the emergency alert on every phone | the flat robot alert voice phones really use |
| Captain Lou | old shrimp-boat captain, 60s | rough Gulf-coast Southern, kind, few words |

## Lines
The approved screenplay (boss, 2026-12-12: "Yes to both"; replaces the "better dialogue" pass). Mo, Grandpa Joe and
Captain Lou: Gulf-coast Southern. Mom: a warm Southern mom. The caption on screen is a short version (8 words max);
record the whole line as written here. Silence, breathing and sound carry the beats between lines.

| id | character | gender variant | exact words | emotion and delivery | target length (s) |
|---|---|---|---|---|---|
| mo_hi | Mo | - | There's my favorite customer. ...Peach is back. Don't tell your mama I gave you extra. | Leaning out of his ice cream window, warm and sly, a little conspiratorial on the last part. Easy drawl. | 4.5 |
| mom_dinner | Mom | - | Hey, slowpoke! Supper's gettin' cold! | On the porch drying a plate, teasing, calling down the street. | 2.4 |
| phone_alert | Phone | - | Emergency alert. Tsunami warning. Move to high ground. Now. | Every phone at once: flat, loud, official robot voice; a hard stop before "Now." | 3.4 |
| joe_run | Grandpa Joe | - | ...Lord. That ain't right. (beat) Kid! RUN! | Quiet, almost a prayer, staring at the sea pulling back; a beat of silence; then breaking into a yell at you. | 3.2 |
| you_mom_F / _M / _N | You | yes | Mom?! | One sharp breath in, then "Mom?!": a scared question, not a scream. | 1.2 |
| mom_run | Mom | - | Baby! Don't look back! Don't— | Running barefoot toward you, desperate; cut off mid-word by the roar (stop sharply on "Don't—"). | 2.3 |
| mom_hand | Mom | - | Take my hand! I got you, I got y— | Arm out over the gate, breathless; cut off by the wave mid-word. | 2.2 |
| mom_goback_F / _M / _N | Mom | yes | No— NO! Turn around! My girl's out there! / ...My boy's out there! / ...My baby's out there! | Far away on the rescue boat, fighting the lifeguard, screaming over rain and water (scared, not pain). | 2.8 |
| mom_radio | Mom (radio) | - | ...it's me again. Day three hundred sixty-five. I know you're out there. I still have your blue blanket. ...They say the last boats go in a hundred days. I'm not getting on without you. Just come east, okay? ...Come east. | Tired, close to the mic, a call she has made every night for a year; holding it together; long pauses where the dots are. Record clean; the game adds the radio and static. | 13.0 |
| lou_raft | Captain Lou | - | ...Ah, shoot, Lou. (pause for the throw, ~2 s) She's been callin' every night, kid. Somebody oughta answer. | A tired sigh to himself; then (after he sets you down) quieter, setting the radio by your hand, kind. | 5.0 |

### Optional efforts (not words; they make "you" sound real)
| id | character | gender variant | sound | delivery | target length (s) |
|---|---|---|---|---|---|
| you_quake_grunt_F / _M / _N | You | yes | (grunt) | The ground lurches under you: a short surprised "hhh-uh!" as you catch your balance. | 0.6 |
| you_surface_gasp_F / _M / _N | You | yes | (gasp, cough) | Bursting up out of the water: a huge gasp for air, then two coughs. | 1.5 |

When an effort has no take, the film plays its own breath and grunt sounds there (Config.CINE_OPENING.Sounds).
