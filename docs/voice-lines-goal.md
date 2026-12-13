# Voice lines: people on the way (goal talk, traders, talkers, warners)

Recorded takes (ElevenLabs) for the people you meet at sea. They react to your goal: Mom is at the Last City, and
the last boats leave on day 100. Upload each take as a Roblox audio asset and put its id in `src/shared/Config.luau`
→ `CINEMA.Voice[<id>] = "rbxassetid://..."`. A line with no id yet is spoken by the built-in text-to-speech.

- **Gender variant**: `_F` = girl, `_M` = boy, `_N` = neutral kid, as in `docs/voice-lines-opening.md`. Lines without
  a variant have one take.
- **Caption**: the game shows a short version (8 words max); record the whole line as written.
- **Target length** = the most seconds the line should last. Shorter is fine.
- Record dry (no reverb, no radio filter; the game adds the radio for radio lines). About 0.1 s of silence at each end.
- Voices: Gulf-coast Southern unless the cast says otherwise. Real people after a disaster: tired, kind, scared,
  stubborn. Never a joke at anyone's beliefs. Kids' game: nothing gory, no swearing.
- A trader's tip never names its place, boss or item in the recorded line: the game marks it on your map and shows its
  icon, so one take works for every run. (Fixed places that never move, like the bus yard, can be named.)

## In the game now (code: GoalTalkService, GoalTalk.client, Config.GOAL_TALK)
Built: 1 (rescued helpers), 3-5 (radio by day; Juno on day 40), 7 (talkers), 8 (Pearl: loot tip; Marcus: "tonight"
tip or loot tip), 9 (Deb: storm or quiet night; Tony: raiders). Recorded-take ids are the ids below (helper lines:
`<id>_<helper>`, e.g. `gt_found_hank`; kid lines `_F/_M/_N`).
Not built yet (record later is fine): 2 (drifters: the game has no drifter rafts yet), 6 (the day-100 dock scene),
`tr_pearl_place`, `tr_marcus_boss` (no reliable boss weak-spot data yet), `wn_kev_bus` (no Big Yellow boss in the
game yet, and a warning must come true).

## Cast
| Character | Who they are | Voice |
|---|---|---|
| You (the player) | about 10 | girl / boy / neutral kid, as in the opening |
| Mom (radio) | your mom, at the Last City | the warm Southern mom from the opening, more tired each call |
| Captain Lou (radio) | the shrimper who put you on your raft | rough, kind, few words |
| Juno (radio) | the Last City's radio operator, 20s | clear, friendly, a little official |
| Hank | gas station owner (rescued helper) | big laugh, loud, kind |
| Rosa | bait shop owner (rescued helper) | quick, warm, practical |
| Coach Dale | high school coach (rescued helper) | coach voice, pep, hides his worry |
| Nurse June | clinic nurse (rescued helper) | calm, soft, "sweetie" |
| Grandpa Joe | old fisherman (rescued helper) | gravelly, slow |
| Mo | ice cream man (rescued helper) | big friendly laugh |
| Drifter | a stranger on a drifting raft (man or woman, 30s-50s) | weary, wary, then kind |
| Sister Grace (talker) | churchgoer, 60s | gentle, sure, quietly hopeful |
| Ray (talker) | oil-field welder, a skeptic, 40s | flat, tired, a little angry |
| Uncle Dwayne (talker) | the uncle who "always knew", 50s | low, leaning in, sure of himself |
| Tasha (talker) | a scared mom, 30s | soft, worn out, holding it together |
| Old Earl (talker) | old fisherman, 80s | slow, quiet, wondering |
| Pearl (trader) | the swap lady on a houseboat, 60s | sharp, fair, sly |
| Marcus (trader) | lifeguard with binoculars, 20s | eager, quick |
| Deb (warner) | weather-watcher with a hand radio, 50s | worried, firm |
| Tony (warner) | night-shift dock worker, 40s | low, nervous |
| Lil Kev (warner) | a kid about 12 on a roof | fast, spooked |

## 1. Rescued helpers: the goal at the rescue moment
After the rescue, each helper plays one of these four exchanges, picked at random (the server picks). With a crew, the
"You" line is spoken by whoever freed the helper. `{helper}` lines are recorded once per helper voice: the id is
`<exchange>_<helper>` (e.g. `gt_told_q_hank`), helper = hank, rosa, dale, june, joe, mo.

| id | character | gender variant | exact words | emotion and delivery | target length (s) |
|---|---|---|---|---|---|
| gt_told_q_<helper> | helper | - | Where you headed, kid? | Catching their breath, curious, sizing you up. | 1.5 |
| gt_told_you | You | yes | East. My mom's waiting. | Simple and sure, a little proud. | 1.5 |
| gt_told_a_<helper> | helper | - | The Last City? Heard they got boats... Count me in. | Thinking it over, then a grin on "Count me in." | 3.0 |
| gt_found_<helper> | helper | - | That your mama on the radio? ...Then we best get movin'. | Hears the radio on your raft; soft on the question, then standing up, decided. | 3.2 |
| gt_knew_<helper> | helper | - | You're goin' for the boats too, huh? Day one hundred. Everybody knows. | Easy, matter-of-fact, a small tired smile. | 3.5 |
| gt_doubt_<helper> | helper | - | A hundred days on a raft? ...Fine. Somebody's gotta keep you alive. | Not convinced, a sigh, then gives in, gruff but caring. | 3.5 |

## 2. Drifters: as you come near their raft
| id | character | gender variant | exact words | emotion and delivery | target length (s) |
|---|---|---|---|---|---|
| gt_drift_hey | Drifter | - | Hey! You hear about the boats out east? | Calling across the water, waving an arm, hopeful. | 2.2 |
| gt_drift_doubt | Drifter | - | Turn back, kid. Ain't no boats. | Flat and tired; they gave up a while ago. | 2.0 |
| gt_drift_thanks | Drifter | - | Your mama's out there? ...Here. Take this. | After you help or trade: surprised, softens, hands something over. | 2.8 |

## 3. Captain Lou on the radio: days 25, 50, 75
| id | character | gender variant | exact words | emotion and delivery | target length (s) |
|---|---|---|---|---|---|
| gt_lou_25 | Captain Lou | - | Quarter way, kid. She's still callin' every night. | Short radio check-in, gruff, a little proud. | 3.0 |
| gt_lou_50 | Captain Lou | - | Halfway. Don't you quit on her. | Firm, like a coach who cares. | 2.2 |
| gt_lou_75 | Captain Lou | - | Three quarters. I can almost see you from here. | Warm, a smile you can hear. | 2.8 |

## 4. Juno on the radio
| id | character | gender variant | exact words | emotion and delivery | target length (s) |
|---|---|---|---|---|---|
| gt_juno_mom | Juno | - | Your mom came by the radio room again. Asked if anybody's seen a kid on a raft. I said yes. | Friendly operator voice; the last three words soft and happy. | 5.0 |

## 5. Mom's calls (more worried as the days pass)
| id | character | gender variant | exact words | emotion and delivery | target length (s) |
|---|---|---|---|---|---|
| gt_mom_30 | Mom (radio) | - | You're doing it, baby. Seventy days. I'm right here. | Proud, close to the mic, holding back tears in a good way. | 3.5 |
| gt_mom_70 | Mom (radio) | - | Thirty days... they're loading the first boats. I told them to wait for you. | Worried, trying to sound calm, a pause after "Thirty days". | 4.5 |
| gt_mom_90 | Mom (radio) | - | Ten days. Please hurry. I watch the water every morning. | Scared now, quiet, almost a whisper on the last part. | 4.0 |
| gt_mom_99 | Mom (radio) | - | Tomorrow... I'll be on the dock. I'm not getting on without you. | Tired, brave, sure. | 4.0 |

## 6. Day 100: the dock (short movie scene)
| id | character | gender variant | exact words | emotion and delivery | target length (s) |
|---|---|---|---|---|---|
| gt_end_mom | Mom | yes | There you are. ...There you are, my girl. / ...my boy. / ...my baby. | On the dock, seeing you; disbelief, then laughing and crying at once; she runs to you. | 4.0 |
| gt_end_you | You | yes | I came east, Mom. | Small, out of breath, hugging her. | 1.8 |
| gt_end_lou | Captain Lou | - | Told you somebody oughta answer. | On the dock behind them, quiet, a proud chuckle. | 2.2 |

## 7. Talkers: what people think happened
Walk up and press the talk button: they turn to you and say one line (the next press: the next line). Each has a belief
like a real person after a disaster; between them they hint at the real story (Deepwell, the Hollow, the wall)
without solving it.

| id | character | gender variant | exact words | emotion and delivery | target length (s) |
|---|---|---|---|---|---|
| tk_grace_1 | Sister Grace | - | My preacher says it's the end times... the Lord's comin' back. | Gentle and sure, not scary; hands folded, looking at the sky. | 3.5 |
| tk_grace_2 | Sister Grace | - | Whatever it is, baby, we look after each other till it's done. | Warm, a hand on your shoulder. | 3.2 |
| tk_ray_1 | Ray | - | End times nothin'. That oil rig did this. | Flat, tired, pointing out to sea. | 2.5 |
| tk_ray_2 | Ray | - | They drilled where they shouldn't. I welded on that rig. I heard it groanin'. | Quieter, a man who feels guilty. | 4.0 |
| tk_dwayne_1 | Uncle Dwayne | - | They knew. Why else build a wall a year early? | Leaning in, low, sure he is right. | 2.8 |
| tk_dwayne_2 | Uncle Dwayne | - | Ask yourself who's dry right now. Then ask who paid for it. | Slow, tapping his temple. | 3.5 |
| tk_tasha_1 | Tasha | - | I just want to know my kids are dry somewhere. | Soft, worn out, looking at a photo in her hand. | 2.8 |
| tk_tasha_2 | Tasha | - | If you see two boys in red life vests... tell 'em Mama's on the pier. | Hopeful, voice catching. | 3.8 |
| tk_earl_1 | Old Earl | - | Seen floods. Never seen water that glows. | Slow, wondering, staring at the water. | 2.5 |
| tk_earl_2 | Old Earl | - | Somethin' came up from way down deep. Fish know it. They swim away. | Quiet, almost to himself. | 3.8 |

## 8. Traders: give one item, get something true
Two buttons: **Give** (the item's icon on it) or **Bye**. The server checks you have the item, takes it and gives the
tip; the tip is true in this run and is marked on your map. Lines name no place: the map marker does.

| id | character | gender variant | exact words | emotion and delivery | target length (s) |
|---|---|---|---|---|---|
| tr_pearl_ask | Pearl | - | Got a fish for an old lady? I know things. | Sly smile, leaning on her houseboat rail. | 2.5 |
| tr_pearl_loot | Pearl | - | There's a stash nobody's touched. I marked it on your map. | Pleased, a little secret. | 3.0 |
| tr_pearl_place | Pearl | - | What you need is over there. I marked it. Go on. | Practical, shooing you along. | 2.6 |
| tr_marcus_ask | Marcus | - | Trade you a bottle of water for what I saw? | Eager, lowering his binoculars. | 2.4 |
| tr_marcus_loot | Marcus | - | Saw a building nobody's been in yet. I marked it on your map. | Quick, pleased, pointing. | 3.0 |
| tr_marcus_night | Marcus | - | Tonight's gonna be bad. Light your fire early. | Serious, quick. | 2.4 |
| tr_marcus_boss | Marcus | - | Big one out there. Hit it where it glows. I marked where. | Excited and scared at once. | 3.2 |
| tr_no | (any trader) | - | Come back when you got somethin'. | Not mean, just a shrug. | 1.8 |
| tr_thanks_mom | (any trader) | - | Go get your mama, kid. | Softening after the trade (goal talk). | 1.6 |

## 9. Warners: a warning that comes true
They speak as you pass (no button). The server picks the line only when that event is really scheduled, so the
warning always comes true.

| id | character | gender variant | exact words | emotion and delivery | target length (s) |
|---|---|---|---|---|---|
| wn_deb_storm | Deb | - | Sky's goin' green. Storm tonight. Tie everything down. | Worried, firm, holding up her hand radio. | 3.0 |
| wn_tony_raid | Tony | - | Saw boats with their lights out past the pier. Watch your stuff tonight. | Low, nervous, glancing over his shoulder. | 3.5 |
| wn_kev_bus | Lil Kev | - | Don't go near the bus yard after dark. Somethin' big lives there. | Fast and spooked, a kid telling a true scary story. | 3.2 |
| wn_deb_calm | Deb | - | Quiet night tonight. Get some sleep, kid. | Relieved, kind (when nothing big is coming). | 2.2 |
| wn_any_mom | (any warner) | - | You're the one goin' east? Then be careful out there. | Goal talk: concern, a nod. | 2.6 |
