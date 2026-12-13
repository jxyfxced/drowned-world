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
| Mom | your mom, about 35, warm | a real mom: warm, a little tired, then scared for you |
| Mo | runs the ice cream shop, 50s | big friendly laugh in the voice, Gulf-coast easy |
| Grandpa Joe | old fisherman, 70s | gravelly, slow, then sharp with fear |
| Phone | the emergency alert on every phone | the flat robot alert voice phones really use |
| Captain Lou | old shrimp-boat captain, 60s | rough, kind, few words |

## Lines
| id | character | gender variant | exact words | emotion and delivery | target length (s) |
|---|---|---|---|---|---|
| mo_hi | Mo | - | Hey kiddo! Tell your mom hi! | Calling across the street from his shop door, happy, waving. Relaxed summer afternoon. | 2.3 |
| mom_dinner | Mom | - | Dinner's ready, sweetie! Come home! | Calling from the porch, hands cupped round her mouth, loving, sing-song on "home". Heard from far away. | 2.2 |
| phone_alert | Phone | - | Wave warning! Get to high ground! | Emergency alert voice: flat, loud, clipped, no emotion. (The game adds the phone speaker sound.) | 1.9 |
| joe_run | Grandpa Joe | - | The sea's going out... Run! | First half low and stunned, almost to himself; a beat; then "Run!" sharp and loud, turning to the street. | 1.6 |
| you_mom_F / _M / _N | You | yes | Mom! | One sharp breath in, then "Mom!" as you realise: fear, not a scream. Short. | 0.8 |
| mom_run | Mom | - | Run! Run to me! | Shouting down the street over a rising roar, desperate but strong, arms out. | 2.0 |
| mom_hand | Mom | - | Take my hand! | Right in front of you, leaning over the gate, out of breath, pleading. Water roaring behind. | 1.3 |
| mom_goback_F / _M / _N | Mom | yes | Go back! My girl is out there! / My boy is out there! / My kid is out there! | On the rescue boat in the rain, shouting at the driver, voice breaking, reaching back. Heard over rain and water. | 1.8 |
| mom_radio | Mom (radio) | - | It's Mom! Boats leave day 100. Sail east! | One year later, on a radio call: hopeful, clear, a little shaky, like reading a message she has said many times. Record clean; the game makes it sound like a radio. | 3.2 |
| lou_raft | Captain Lou | - | This raft's yours, kid. Go find her. | Gruff and kind, a grunt of effort as he sets you down on the raft, then the line, quiet. | 3.5 |

### Optional efforts (not words; they make "you" sound real)
| id | character | gender variant | sound | delivery | target length (s) |
|---|---|---|---|---|---|
| you_quake_grunt_F / _M / _N | You | yes | (grunt) | The ground lurches under you: a short surprised "hhh-uh!" as you catch your balance. | 0.6 |
| you_surface_gasp_F / _M / _N | You | yes | (gasp, cough) | Bursting up out of the water: a huge gasp for air, then two coughs. | 1.5 |

When an effort has no take, the film plays its own breath and grunt sounds there (Config.CINE_OPENING.Sounds).
