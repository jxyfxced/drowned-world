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
Rewritten for "better dialogue" (boss, 2026-12-12). Mo, Grandpa Joe and Captain Lou: Gulf-coast Southern. Mom: a warm
Southern mom. The caption on screen is a short version (8 words max); record the whole line as written here.

| id | character | gender variant | exact words | emotion and delivery | target length (s) |
|---|---|---|---|---|---|
| mo_hi | Mo | - | Hey, kiddo! Tell your mama the peach is back! | Calling across the street from his shop door, big grin, waving. Easy Gulf-coast drawl, lazy summer afternoon. | 3.3 |
| mom_dinner | Mom | - | Supper's ready, sweetie! Come on home! | Calling from the porch, hand cupped by her mouth, loving, sing-song on "home". Heard from down the street. | 2.7 |
| phone_alert | Phone | - | Emergency alert. Tsunami warning. Move to high ground now. | The flat, loud robot alert voice phones really use; clipped, no emotion. (The game adds the phone speaker.) | 3.3 |
| joe_run | Grandpa Joe | - | Water's pullin' back... that ain't right. ...RUN! | Low and stunned, half to himself, staring at the sea; a beat; then "RUN!" sharp and loud, turning to the street. | 3.4 |
| you_mom_F / _M / _N | You | yes | Mom?! | One sharp breath in, then "Mom?!" as you realise: a scared question, not a scream. Short. | 1.3 |
| mom_run | Mom | - | Don't look back, baby! Run to me! | Shouting down the street over a rising roar, desperate but strong, arms out. | 2.6 |
| mom_hand | Mom | - | Grab my hand! I got you, I got you! | Right in front of you over the gate, out of breath; the "I got you" fast and breathless as she grabs you. | 2.5 |
| mom_goback_F / _M / _N | Mom | yes | Turn around! Please! My girl's still out there! / ...My boy's still out there! / ...My baby's still out there! | On the rescue boat in the rain, shouting at the driver, voice breaking on "Please", reaching back. Over rain and water. | 2.9 |
| mom_radio | Mom (radio) | - | Baby, it's Mom. If you hear this... the last boats leave in a hundred days. I'll wait. Just come east. | One year later, a radio call she has made many times: tired, hopeful, holding it together; small pause before "I'll wait." Record clean; the game makes it a radio. | 6.0 |
| lou_raft | Captain Lou | - | Heard your mama on the radio. Raft's yours, kid. Go get her. | Gruff and kind, a grunt as he sets you down, then the line quiet and warm, a little proud. | 5.0 |

### Optional efforts (not words; they make "you" sound real)
| id | character | gender variant | sound | delivery | target length (s) |
|---|---|---|---|---|---|
| you_quake_grunt_F / _M / _N | You | yes | (grunt) | The ground lurches under you: a short surprised "hhh-uh!" as you catch your balance. | 0.6 |
| you_surface_gasp_F / _M / _N | You | yes | (gasp, cough) | Bursting up out of the water: a huge gasp for air, then two coughs. | 1.5 |

When an effort has no take, the film plays its own breath and grunt sounds there (Config.CINE_OPENING.Sounds).
