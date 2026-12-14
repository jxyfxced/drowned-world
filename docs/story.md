# Drowned World — Story bible

First draft by B-AI (2026-12-09). Brothers: change anything; code reads the texts from `src/shared/Config.luau`
(`-- Story`) and cutscene shots from `src/shared/Cutscenes.luau`, so wording changes don't need code.
Rule for every part below: **short**. Players read a line, not a page. Bosses are 2–3 minutes, beatable by a
crew in one try if they pay attention (ideas.md: players hate long bosses they must farm).

## 0. The whole story in short (brother A 2026-12-09: "tell me the whole story")
1. **Before.** Sunny Bay is a sunny beach town. A drilling company, **Deepwell**, drills a very deep hole in the sea floor.
2. **March 14.** Deepwell throws the town a big party on the pier. At 2:14 pm the drill breaks into a giant cave of water
   under the sea (the **Hollow**). Quake. The water starts coming up, one floor a week, for a year. Everyone flees to roofs,
   buses take people away, planes drop orange aid crates... then the drops stop.
3. **Something came up with the water.** Hollow animals that live in the dark by copying things: **mimics** (a crate, a
   barrel, a plank that moves). They love heat and light, so they come to your fire at night. Hollow water also slowly
   changes people and animals who live in it for months (glowing, barnacles): those are the **bosses**.
4. **A year later (you).** The town is drowned and wrecked: roofs, the pier and the mall stick out of the sea, mud lines
   on every wall, junk floating everywhere. A radio says **"We are dry. Sail east."** You and your crew get a little raft
   at the Marina dock: grab junk, fish, build, survive.
5. **What you find out, place by place.** Every place has a clue with the same date: the school, the buses, the mall were
   all at Deepwell's party. The mall sells "Deepwell Homes, life behind the wall". Big Sal's aid list says the planes
   were sent to "Deepwell site B (the wall)". Someone chose a walled town over Sunny Bay.
6. **The five Acts (100 days each).** Suburbs → downtown → airport → port → the Last City. Each ends with a boss in a
   landmark: Shellback the scoreboard crab, the Lineman, the Beacon, the Harbormaster (Juno's mother), the Mother.
7. **The truth (Acts IV–V).** The **Last City** is Deepwell's own town: they built its seawall a year *before* the flood.
   They knew. Juno, the radio girl, learns it with you and says it on air. The **Mother**, the first creature out of the
   hole, only wants to go home under the city. You guide her down, the gate opens: "The wall was built for a few. Now it
   is for everyone." The water goes down a little.

### Meanings → what you do (brother A 2026-12-09: "include meanings behind things to get the game some mechanism")
Every rule in the game comes from the story, so kids can guess it without reading:
| In the story | So in the game |
|---|---|
| Mimics love heat and light | At night they swim **to your campfire** first: guard the fire (MIMIC_SEEK_FIRE) |
| They copy floating junk | A crate that drifts *toward* you is a mimic; real junk drifts with the current |
| The flood came up one floor a week, for a year | Places are sunk to the ground floor, with a **mud line** where the water stood; climb up to loot |
| A year of storms | Lamps, railings and chairs are knocked over or gone; junk floats around every place |
| The water is going down (the hole was capped) | Each Act more of the town sticks out (WaterLevelService) |
| Gators came out of the canals and ponds; a fed gator is lazy | Throw a fish to a gator to calm it |
| Big Sal lives on his water tank | When he drops he drinks and comes back orange: hit the valve again |
| People who stayed shared and planted | Rose's seed packet → a garden box on your raft; Old Gil's tide chart → a fishing spot |
| Aid planes dropped orange crates, then stopped | Orange crates in the sea = good loot; Sal's list tells you where they went |
| Changed people are not evil | Beaten bosses turn back into people and sail off |

### Light, torches and Hank (2026-12-09)
- **Why light matters:** Hollow animals live in total dark. They are drawn to light but can't stand inside it. So the
  campfire's glow is a **safe circle**: mimics swim up to its edge and circle there, hitting only what is outside.
  Torches and lanterns on your raft's edge floors push the circle out (a lantern further than a torch). Fire out =
  the circle is gone. (Like the campfire circle in the survival hits; config LIGHT_*, TORCH_KINDS.)
- **Hank** ran Sunny Bay Gas, the place closest to every raft. He stayed "to keep a light on for the boats" and lives on
  a plank float with two torches by the pumps. He's the first person a new crew meets: he gives two torches and says
  what light is for, then a tip each visit. Places further out have no light: that's where it gets dangerous.

### Proposal (waiting for brother A's yes): the Barnacle Crew and Hollow Pearls
Brother A: "make mimics something better towards the storyline ... base it off a popular show ... like One Piece
would have the fruits". Inspiration, our own names and art only:
- **Enemies = the Barnacle Crew** (inspired by the cursed sailors of pirate movies who became part of the sea). People
  who stayed on the water too long and drank Hollow water turn half sea-creature: a crab claw arm, a starfish face, a
  coral back. They sail at night on junk boats toward light (they want to be warm and human again). That's the story's
  own rule (Hollow water changes people), so they are not random. Beaten ones turn back into people and swim off.
  Kinds by Act: Deckhands (Act I, slow, a claw), Divers (Act II, jump from the water), Anglers (Act III, carry a light
  that lures you out of your circle), Riggers (Act IV, pull pieces off the raft). Mimics stay as rare "junk that moves"
  (they are the Hollow's small animals, part of the same mystery).
- **Powers = Hollow Pearls** (inspired by the anime's power fruits): rare glowing pearls from deep wrecks and bosses.
  Eat one = one power for the whole run, one pearl per player: **Tide** (dash across the water), **Coral** (hard skin,
  half damage), **Glow** (you are a walking torch: your own safe circle), **Ink** (a cloud that blinds enemies),
  **Current** (pull floating junk to you). The catch, like the anime: **pearl eaters can't swim**: in deep water they
  sink and must be pulled out (the gull or a crewmate). Teams need both kinds of player.

### Mutants: the Soggies and the changed animals (brother A 2026-12-09: "zombies from being mutated and animals that are mutated and different evolutions")
This replaces the waiting "Barnacle Crew" proposal above with what brother A asked for.
- **Why they exist:** the same rule as the bosses. Hollow water changes living things. People who stayed in town and
  drank the flood water for weeks turned into **Soggies**: slow, soaked, grey-green skin, sad zombie faces, seaweed and
  barnacles on their clothes. They are not dead and not evil. They shuffle toward warm light and grab at anyone near it.
  Animals that lived in the water changed too.
- **Evolutions (stage 1 → 2 → 3):** the longer something soaks in Hollow water, the more it changes. A mutant left
  alone **evolves**: it glows teal, shakes, and grows into the next stage. You see it happen. Further from your raft,
  they start at a higher stage, so harder means further away and nothing is locked.
  | Line | Stage 1 | Stage 2 | Stage 3 |
  |---|---|---|---|
  | People | **Soggy** (slow, weak grab) | **Barnacle** (bigger, coral on the back, faster) | **Brute** (huge, coral armour, heavy slam) |
  | Crabs | **Snapper** (small, quick pinch) | **Clawster** (bigger, coral shell) | **Tank Crab** (giant claw, a traffic cone stuck on its back) |
  | Raccoons | **Bandit** (steals, quick bite) | **Coral Coon** (spiky back) | **Brute Coon** (huge, crab-claw paw) |
- **Beaten:** people turn back, the Hollow lets go: the Soggy flashes white, becomes a normal (wet, confused) person,
  says "Huh? Where am I?" and swims off. Animals shrink back to normal and scurry into the water. No gore, never killed.
- **Tells (so kids can dodge):** a mutant stops, shakes and glows red for half a second before it hits.

### Mutations: things glued together by the flood (A-AI 2026-12-12, brother A: "everything that's in the game ... some type of mutation ... so enemies look cool ... more connected so it looks alive")
- **Why it happens:** Hollow water is sticky with Deepwell gunk (the drilling mud from Rig 7, §1). Out in the open sea
  and at night, where the gunk is thickest and the Hollow glow comes up, it glues bits of drowned things onto the
  creatures living in them: a mimic that hid in a trash can keeps the can, a crab that crawled into a chest keeps the
  chest. Nothing new is invented: every mutation mixes two things the player already met. They are the same creature,
  only "stuck together", so they are a bit tougher or have one new trick. Beaten, the gunk washes off (it fades away)
  and the creature acts like its normal self (people still turn back, animals scurry off).
- **Where:** anywhere, from day 1, but rare near your town and by day; much more common far from town and at night
  (nothing locked, only harder further out). Seeing one puts its card in the Notebook (J, Guide, MUTANTS).
- **The ten (Config.MUTATIONS):**
  | Mutation | Made of | Twist |
  |---|---|---|
  | Crab-Leg Mimic | mimic chest + crab legs | runs much faster |
  | Cone-Head Mimic | mimic chest + traffic cone on the lid | extra tough |
  | Trash-Can Mimic | mimic chest inside a trash can | spits junk (red circle, step out) + Plastic drop |
  | Chest Crab | Snapper living in a mini mimic chest | tough, drops coins |
  | Glow Crab | crab + Neon's jelly on its back | zaps round itself (red ring) |
  | Barnacle Gull | gull/cormorant/pelican + barnacle shell | takes more hits, drops coins |
  | Fin Lizard | iguana + Fin's fish fins | spits water from far |
  | Jelly-Lamp Soggy | Soggy + a glowing jelly on its head | zaps round itself |
  | Trash Bandit | raccoon in a trash can | tough, drops Scrap and Plastic |
  | Claw Deepling | Deepling + a Clawster claw | tough, snapping claw |
- **Alive details (same day):** every mimic is now a little chest whose lid clanks and bounces when it moves and
  never shuts, because its tongue and eyes are in the way; the eyes peek out and follow you. Mutation pieces move on
  their own: legs skitter, the cone wobbles, the can lid rattles, the jelly pulses and glows, fins flap, the claw snaps,
  googly eyes follow you and blink.

### Trapped helpers (rescue; brother A 2026-12-09: "they are usually trapped and you have to kill enemies or help them however they were trapped, then a very short cutscene introduction and they teleport to your base")
The helpers you meet at sea (Hank, Rosa, Coach Dale, Nurse June, Grandpa Joe, Mo) are survivors from the movie. Each is
stuck on a little float by the place they ran to, and needs you:
- **Guarded:** mutants climbed onto their float and the helper is backed into a corner. Beat every mutant.
- **Netted:** they fell into an old fishing net and can't get out. Cut the 3 ropes (hold the button on each rope).
Then a **5-second introduction** (two shots: who they are, what they will do for you): "I'm Nurse June! Thank you!" /
"I'll help your crew. See you at the raft!". The helper then appears on your raft (a corner floor) and keeps working
there: gifts, tips and their shop. The MISSING board shows them **SAVED**.
Why it makes sense: they waited for a boat for weeks; the light of your raft is the first help they saw.

## 1. What happened (the truth; players learn it Act by Act, table in §3)
Rewritten by B-AI 2026-12-09 for the rule "the story must make sense" (CLAUDE.md): one cause, no "nobody knows".
- **The Deepwell.** A deep-sea drilling project far off the coast drilled through the ocean floor into a huge sealed
  water cave under the seabed (geologists called it the Hollow).
- **March 14 (day 0).** The drill broke into the Hollow: a seafloor quake, then the cave water pushed up for a year.
  Forty days of rain came on top (steam from the quake). Cities went under about one floor a week. The intro's
  emergency alert is dated this day.
- **The mimics came up with the water.** Animals from the dark of the Hollow, where the only way to eat is to look
  like something else. Up here they copy what floats: a plank, a crate, a barrel. The first news clips called them
  "driftwood that moves". They like heat and light, so they come to the raft at night.
- **Hollow water changes living things** (brother A, 2026-12-09: bosses are creatures and mutated people). The
  water that came up from the Hollow glows faintly blue-green at night. Animals and people who lived in it for months
  slowly changed: bigger, stranger, glowing, half sea-creature. Small Hollow animals are the mimics; the **bosses** are
  big creatures and changed people, each living in a drowned landmark at the end of an Act.
- **All ages:** changed, never gory. Barnacles, fins, glowing spots, funny-scary faces (think spooky cartoon, not
  horror movie). Changed *people* are not killed: beating them breaks the Hollow's hold and they turn back (tired,
  confused, then they sail off on a buoy). Creatures sink back into the deep.
- **The Last City** was the Deepwell's own shore town, with a seawall built *before* the flood. The company knew the
  risk and built the wall first: that is the secret found in Act IV.
- **The water is going down** because Last City engineers capped the Deepwell hole in year one. The Hollow fills back
  slowly; each Act more of the old world sticks out (WaterLevelService shows it).
- **The Mother** (Act V boss) is the first thing that came up the drill pipe on March 14: a huge, very old Hollow
  creature. Every mimic is one of her young. She pushes at the seawall because the capped hole is right under the
  Last City harbor and she wants to go home.

### Where it happens (brother A, 2026-12-09: the animals must fit the place)
**Sunny Bay, a warm town on the Gulf coast, a place like Florida:** canals behind the houses, palm trees, golf-course
ponds, a marina, a port. That is why the first thing in the water is not a shark but **alligators**: they came out of
the canals and ponds when the sea rose. Signs, radio and props should say so (Sunny Bay Marina, "GATOR CROSSING" road
signs, a mini-golf gator statue, airboats, pink flamingo lawn birds).

### Evidence the player sees ("based on real events" feel)
Every story text is a piece of evidence with a date or a source, never a narrator explaining:
- **Emergency alert** and **news clip** (intro, dated), **radio logs** with a day number (Juno, each Act),
  **things found on bosses** (Act I: a Deepwell crew badge; II: a maintenance tag; III: a flight log; IV: the
  seawall plans), **bottles** from before the flood (`BOTTLE_OLD_MESSAGES`, dated by flood day).
- **MISSING posters** (2026-12-09, like 99 Nights' missing-kid board): families pinned posters of the townspeople who
  never reached the evacuation buses. Each crew's campfire board shows the 3 lost in its sea with where they were last
  seen. Found ones get FOUND! and help you (trader, tips). The goals card after the opening says it plainly:
  "Survive 100 days · Find the missing people, they will help you".
- Every cutscene answers, in order: **what just happened, why it matters, what to do next**. The last caption is
  always the "next" (Config `STORY_RADIO[act].Next`).
- **Young kids play** (CLAUDE.md): every caption is one idea in at most ~8 easy words. The date and source go in the
  small speaker line above it ("Emergency alert · March 14"), so the evidence stays without long reading.

### Place clues (Act I; map.md §9 lists every place's clue)
- **Sunny Bay Pier (ferris-wheel pier, SE 400; B-AI draft 2026-12-09).** The old fun pier at the end of the beach:
  a ferris wheel, game booths, a snack shack, all on stilts above the water. A faded banner over the gate reads
  **"DEEPWELL FAMILY FUN DAY · MARCH 14"**: the drilling company paid for a party on the pier the day the quake hit,
  so the town was out on the beach when the water came. The wheel stopped mid-ride; one car is still stuck at the
  top. What to do there: climb the wheel's frame to the top car for its loot (the prize booth's best prize), and keep
  an eye on the water under the stilts (gators like the shade). All ages: the riders got off; only bags and prizes
  were left behind.
- **Sunny Bay Bus Yard (school bus depot, WNW 700; B-AI draft 2026-12-09).** The school's yellow buses sit in two
  rows, half under water. A route board by the office says **"MARCH 14 · ALL BUSES → PIER · DEEPWELL FUN DAY ·
  back by 5!"**: every bus took the kids to the company party on the pier, so the buses were parked and empty when
  the water came (all ages: nobody was on them). It ties the town together: school, buses and pier all point at
  Deepwell's party. What to do there: break into the office and the garage, hop across the bus roofs, climb the
  garage stairs to its roof for the prize; gators wait in the puddles between the buses.
- **Sunny Bay Mall (downtown shopping mall, N 800; B-AI draft 2026-12-09).** The biggest building downtown: two
  floors of shops, the ground floor under water, a car park on the roof. By the entrance stands a shiny sales
  kiosk: **"DEEPWELL HOMES · LIFE BEHIND THE WALL · NOW SELLING"**, with a model of a little town behind a tall
  seawall. Nobody in Sunny Bay knew why a drilling company sold houses behind a wall; players learn later that it is
  the Last City, built before the flood. Signs on the shop doors: "CLOSED FOR FUN DAY". What to do there: break into
  the food court and the department store, climb to the roof car park for the prize. All ages: the mall was closed,
  nobody inside.
- **Sunny Bay Elementary (the school, NNW 660; B-AI draft 2026-12-09).** A two-storey brick school with a gym, a
  bell tower and a flagpole; the ground floor is under water, the upper classrooms and the flat roof stand above.
  The marquee sign out front still reads **"NO SCHOOL MARCH 14 · FIELD TRIP: DEEPWELL FUN DAY AT THE PIER"**: the
  whole school was out at the pier party, so the classrooms were empty when the water came (all ages: nobody
  inside). In a classroom window hangs a science-fair poster: "MY VOLCANO by Mia, 3rd grade · Deepwell drills to
  the middle of the Earth!" (a kid's joke that is closer to the truth than anyone knew). What to do there: break
  into the classrooms and the gym, climb the stairs to the roof for the prize. The gym was the town's storm shelter:
  a National Guard team set up there the night before and left in a hurry, so a rare **Army Radar** (dots for where
  everyone is) can still be found in it (A-AI 2026-12-10, `Config.LOOT_PLACE_DROPS`). Plain boat **Radars** come
  from the pier's boats, the gas station's marine shop and the mall's electronics store.
- **Seabreeze Hotel (the rooftop garden, WSW 450; B-AI draft 2026-12-09).** A pink three-storey beach hotel on
  Beach Road, past Gator Golf; the ground floor is under water. On its flat roof the people who stayed grew a real
  garden: raised boxes of tomatoes, sunflowers and corn, a little glass greenhouse, a tool shed, rain barrels,
  string lights. A chalkboard says "ROOFTOP ROOTS · PICK RIPE"; a note pinned on the shed reads **"Gone after the
  aid boats to the wall. Water the tomatoes! Take seeds, they're for anyone. — Rose & the cats"**. Rose is the
  grandma on the drifter raft *Grandma's Porch*: she kept this garden for months, then followed the aid drops
  toward Deepwell's wall (the same trail as Big Sal's list). Her seed packet on that raft is from this roof. What to
  do there: break into the greenhouse and the tool shed, climb the side stairs to the roof for the prize, and see
  that people really lived up here. All ages: the garden is alive and green, nobody is left.
- **Sunny Bay Fire Station (Station 1, NE 380; B-AI 2026-12-10).** A red-brick two-storey firehouse on Coastal
  Highway east, its ground floor and apron under water; one bay door is open and the red fire truck sits half sunk in
  it. A floating dock runs along the front and a metal stair climbs the side to the flat roof (siren, prize). On the
  dock stands the dispatch whiteboard, still in red marker: **"STATION 1 · MARCH 14 · ALL UNITS → THE PIER ·
  DEEPWELL FUN DAY (back by dark)"**. Every crew in town was sent to Deepwell's fun day at the pier, so nobody was
  here when the water came: the same March 14 trail as the school marquee and the bus route board. What to do
  there: break into the firehouse and search the fire truck, climb the stairs to the roof for the prize.

- **Sunny Bay Clinic (SSW 480; B-AI 2026-12-10).** A bright white-and-blue two-storey town clinic by the canal, red
  cross over the door. Its car park is under water and the ambulance sits under the front canopy with only its roof
  and light bar above the waves. A metal stair climbs the side from a small floating landing to the flat roof and its
  helipad (prize). On the landing stands the clinic's notice board: **"CLINIC CLOSED MARCH 14 · FIRST AID TENT →
  THE PIER · DEEPWELL FUN DAY (back by dark)"**. Even the nurses went to the pier that day, so the clinic was empty
  when the water came: the same March 14 trail as the fire station and the school. What to do there: break into the
  pharmacy and search the ambulance, climb the stairs to the helipad for the prize. All ages: no patients, no beds
  left behind, just a tidy empty clinic.
- **Sunny Bay SuperMart (ESE 430; B-AI 2026-12-10).** The town's cream-and-green supermarket on the beach side, its
  car park and the bottom of its shop windows under water; carts lie tipped over by the doors and the white delivery
  truck sits half sunk at the loading dock. A ladder on the side wall goes up to the flat roof (air-con units, prize).
  On the landing by the door stands the store's sign board: **"CLOSED MARCH 14 · FREE ICE POPS AT THE PIER ·
  DEEPWELL FUN DAY (back by dark)"**. The store gave its cold stock away at the fun day, so the shop was empty when
  the water came: the same March 14 trail as the fire station, the clinic and the school. What to do there: break
  into the aisles and search the delivery truck, climb the ladder to the roof for the prize. All ages: an empty shop,
  no people.

### What really happens after a flood like this (brother A 2026-12-09: "think about what would happen if the story really happened")
A slow flood (one floor a week) doesn't empty a town in a day. What real floods show, and what the game shows for it:
- **Most people leave, some stay.** Buses and boats took most people inland in the first weeks. The ones who stayed
  climbed: roofs, parking garages, the top floors of apartment blocks. **HELP** and **WE HAVE WATER** are painted on roofs.
- **Aid comes, then stops.** For a month planes dropped orange supply crates. Then the drops stopped, and nobody said
  why. (Answer, Act IV: the drops were sent to the Deepwell's walled town instead. The first proof is found in Act I.)
- **Neighbours band together.** A whole apartment block becomes one crew that shares water and guards its roof.
- **Clean water runs out first.** People who drink the flood water for months start to change (that is how the Hollow
  water reaches people; story §1).
- **Everyone builds boats from junk:** doors, pallets, barrels, kiddie pools. Other survivors drift past on rafts, each
  one built from what that person loved or knew. Some trade, some steal at night.
- **Animals look for dry ground too:** gators from the canals, and **iguanas** (Florida is full of them) that climb onto
  anything dry: roofs, piers, rafts.

### Seashell Apartments, the drowned apartments (renamed from Palmetto Courts 2026-12-12: friendly beach-town name; replaces the three islands; brother A: "islands don't come out of nowhere ... like cities, even a hood with a hood boss")
- **The place.** The low part of town by the canal: four old apartment blocks around a courtyard, a corner store, a
  basketball court on a garage roof, a water tower. It flooded first; only the top floors and roofs stick out. The
  roofs are joined by planks and ladders the residents laid. Painted on the biggest roof: **"SEASHELL APARTMENTS · WE
  STAYED"**. Bearing S, about 300 from the start (the canal side of town, where the islands were).
- **The apartment boss: Big Sal, "the Super".** The building superintendent who kept everyone alive: he fixed the pumps,
  shared the aid crates, guarded the roofs. When the drops stopped and the clean water ran out, he drank the canal
  water and kept going. Months of Hollow water changed him: huge barnacle arms, a glowing blue-green water-tower
  tank on his back like a backpack, a ring of keys that rattles. He now keeps every crate on the roofs for "his
  people", and nobody may land. Funny-scary, never gory.
- **His intro (brother A 2026-12-10: "busy until he spots you").** Walk up and Sal is busy: he counts and pats his
  crates, scratches his belly, hums ("La la la, my crates..."). He doesn't see you until the close-up: he jumps,
  points (a red ❗ over him) and shouts "HEY! Nobody takes my crates!". Then the tip: dodge red, hit the glowing valve.
  Why it matters: he isn't a monster hunting you, he's a tired man guarding food for his people, so he only fights
  when you come for his crates. What to do next: hit the valve when it glows.
- **Fight (rooftops, any time; jobs first: hit 2 of his crate piles to make him come out).** Telegraphs: a red circle
  then **Trash Toss** (a barnacled trash can lands), **Hose Spray** (a red strip, pushes you back toward the edge),
  **Iguana Call** (2-3 iguanas climb up the walls). After each Hose Spray his tank glows: hit the **glowing valve on
  his tank** (weak spot). Three valves = he is beaten.
- **After:** the Hollow lets go: Sal sits down, tired, back to a normal (wet, grumpy) man. "I just wanted to keep
  them safe." He gives the crew the thing he found in the last aid crate: an **aid-drop list** "MARCH 30 · ALL
  DROPS → DEEPWELL SITE B (THE WALL)". What it means: the help was sent somewhere else. Why it matters: someone
  chose the walled town over Sunny Bay. Next: "Follow the planes. Sail on."
- **Sal's roof (lair plan, A-AI 2026-12-14; brother A: "make big sal like not under water he needs like a scene / base").**
  The flood took his block up to the last floor, so Sal built up: the top floor of his block still stands out of the
  water, and he nailed a plank deck onto its front on pilings and floating drums, with two plank ramps down to the water
  (that is how you walk up to him). It is the place he guards, so it shows his life without a word on it: his old
  water tank on steel legs at the back (a faint blue-green glow at its seams, the same Hollow water as the tank on his
  back), a hose from it to his reel, his "throne" (an old armchair on a pallet under a faded beach umbrella, walled in
  by stacked aid crates), the key board with every apartment's keys, a blue tarp over his cot and radio, the bucket
  garden he waters while he is busy, tires, drums, plywood, an AC box, and warm string lights on poles so the roof glows
  at night. The middle of the roof is open: room to walk round him, dodge and fight. The fight is all on the dry deck;
  a hose spray can still shove you off the side into the water, and you climb back up the ramps. New move so he isn't
  standing still: **Belly Charge** (red lane to you, he crouches, then thunders across the deck and lands with a
  shockwave), so he ends each charge somewhere else on his roof. No new entrance movie (brother A: "not entrance
  scene"); his old "busy until he spots you" intro now plays on the dry roof.

**Rosa's cast net (2026-12-10).** You don't throw a hook: Rosa ran the bait shop on the pier, and the net you throw is the bait shop's cast net she kept on her balloon cart. When you find Rosa she can say it is hers (line still to add to her talk); the net is the tool every crew starts with because she handed them out the morning of the flood.

### The dinghy (A-AI 2026-12-10, brother A: "also transportation")
Sunny Bay Marina sank with its boats still tied up. Its little white dinghies float upside down among the junk, and their
outboard motors still run after a dry-out: bring planks, plastic and scrap to your Workbench
and you can patch one up. The crew's dinghy waits at the raft's east edge; it is how you reach the far places (the
School, the Mall, the missing people) faster than swimming, and how you get home before dark.
Two more come from the same drowned marina (brother A: "couple different boats, something they have in Florida"): a rental Jet Ski from the beach hut (fast, two riders) and a swamp-tour Airboat from the Gator Golf tour dock (a big fan, four seats, it slides in turns). Better boats take a hotter fire to fix: the Workbench needs fire level 2, 3 and 4.

### Captain Lou's swap boat (the shop; A-AI 2026-12-10, brother A: "shops shouldn't be from missing NPCs")
- **2026-12-12: Lou comes and goes.** He is a trader, so he trades up and down the coast: two days moored by your raft, then one day away (he sails out at dawn and back in the next dawn, horn and all). While he's gone his orange buoy shows ⛵ and a ☀️ for each sunrise until he's back. His stall got a red-and-white awning and better deals.
Lou Batiste ran the shrimp boat *Miss Sunny* out of the Sunny Bay marina. He was out on the water when the sea came
up, so his boat floated instead of sinking, and now he putters between the rafts swapping what he salvages (planks,
rope, torches, air tanks, medkits) for the old town's coins that wash out of the drowned cash registers and safes.
He is not a missing person and never joins your crew: he is the one grown-up who stayed afloat on his own. His boat
is moored a short swim from every raft: orange vest, navy cap, a chalkboard "SWAP SHOP" menu and price tags on
crates. Why coins still matter: "Money's money, kid. When the Last City opens its gates, they'll want to see some."
(a small hook for Act V). The rescued helpers no longer sell anything: they work your base (HelperJobService).

### Drifters: other people's rafts (side quests; brother A: "NPC rafts you raid ... little but crucial things on their base, base made from their personality")
Other survivors' rafts drift around the town. Each raft is built from its owner's life, so you can tell who lives
there before you meet them. Board it, find the owner's **stash**, and take the one small thing that matters. Some
owners are friendly (they wave and let you), raiders defend theirs (low damage, they shove you into the water).
| Raft | Owner | What it looks like | The crucial thing in the stash |
|---|---|---|---|
| **The Tackle Box** | Old Gil, a retired fisherman | nets hung to dry, a cooler, rods, a bait bucket, a gull on the mast | **Tide chart**: marks the best fishing spot on your compass |
| **Signal Shack** | Dot, a teen radio fan | antennas, a solar panel, tangled wires, a car battery | **Radio battery**: Juno's next log comes in early |
| **Grandma's Porch** | Rose and her three cats | a porch roof, a rocking chair, potted plants, laundry line | **Seed packet**: a little garden box for your raft |
| **Scrap Pile** | Bo, a raider | spiky barrels, sheet-metal walls, an alarm bell, stolen stuff | **Deepwell keycard**: the first clue that the Deepwell had a gate |
Friendly owners say one line ("Take it, kid. Bring luck."). Bo rings his bell and chases you off his raft.

### Iguanas (small land pests; the islands', roofs' and drifters' animal)
Green iguanas climb onto dry things: roofs at Seashell Apartments, the pier, drifter rafts, sometimes your own raft's
edge. They hiss, then run at you and nip (**low damage**). One hit and they flop into the water. All ages: no blood.

### Stray dogs (pets left behind; Dogs v1, 2026-12-09)
When Sunny Bay flooded, families left in a hurry and many dogs were left behind. They climbed onto the highest dry
roofs (Palm Street's houses, the Bus Yard office and garage) and waited. They are **hungry and scared, not evil**.
- Come close with nothing to give and a stray growls, its eyes flash red (the tell), then it runs at you and bites
  (a bit harder than an iguana). Hit it a few times and it yelps and jumps into the sea to swim off.
- Come close **holding a grilled fish** (Dogs v2: cooked food in your hand, not a raw fish in the bag; it smells it from the roof) and it sniffs and wags instead. Hold E to feed it: hearts, and it's yours.
  It trots after you (Follow) or waits where you left it (Stay). Up to 2 dogs each. They go home with you at the
  end of a run (they reset with everything else).
- Meaning: the flood broke homes, not loyalty. A dog you feed stays by you, like the gull. All ages: no blood.

### The Dock (the lobby; 2026-12-09)
Sunny Bay Marina's rescue dock, the last dry pier in town. The Coast Guard left small rescue boats tied at the slips:
each takes up to 4 people out to a raft built from the marina's wreckage. That's why you wait for a boat and sail
together (the countdown is the boat's engine warming up; the horn is it casting off). The jobs are what townspeople
were before: the bait-shop fisher, the scrapyard scavenger, the beach guard. The board on the harbor office lists
the crews who lasted the longest. Nothing here contradicts the Deepwell mystery; the Dock is just where it starts.

### The opening: "The Day the Sea Came Up" (after the Dock countdown; rewritten again 2026-12-09)
Brother A: "a cut scene before there was water in the town ... showing the town, climax to getting flooded, like they
get home trying to rush to family ... and ending is you walking up on the raft", and "fix things like randomly floating
balloons, why actors are where they are". So the movie now starts in the **dry town**, builds to the flood while you
run home to Mom, and ends with you stepping onto your raft one year later. ~58 s, captions ≤ 8 easy words, Skip lands
you on your raft. Cast: **you** (your avatar), **Mom** and your little brother on the porch, townspeople with a reason
to be where they are, **Juno** (radio voice). The dry town is a client-only set built high in the sky (CutsceneSets
`Town`), forced to 2 pm daylight.

**Rebuilt as a movie (A-AI 2026-12-12, cinema-1; the boss: "more like a movie, not explained ... camera movements,
first person views ... breathe, grunts, clothing, water ... with dialogue").** No narrator: the story is in what people
do and the few things they say (each line ≤ 8 words; script and recorded takes: `docs/voice-lines-opening.md`). Shots
1–8b below are replaced by the `Flood` set (`src/client/CineOpening.luau`, times in `Config.STORY_OPENING`):
Open (crane down over the beach into gold sunset light, onto you at the corner; sound before picture) → Walk (your
eyes: walking home, head bob, your hands; Mo waves "There's my favorite customer. ...Peach is back. Don't tell your mama I gave you extra.") → Mom (long lens over your
shoulder: Mom on the porch far up the street, "Hey, slowpoke! Supper's gettin' cold!") → Ripple (a lemonade glass
shivers; focus pulls to the rig as its flare bursts) → Quake (your eyes: the ground lurches, you stumble, hands up;
balloons fly; car alarm) → Phone (your eyes: the red alert in your hand, "Emergency alert. Tsunami warning. Move to high ground. Now.") →
Recede (over Grandpa Joe's shoulder: the sea draws back off the sand; music stops dead; "...Lord. That ain't right. ... Kid! RUN!")
→ Turn (close on your face: "Mom?!") → Run (your eyes: sprinting home, breath, feet, backpack; Coach Dale shoves Max
clear of the rolling pickup; Mom, cut off: "Baby! Don't look back! Don't—") → Back (you look back: the wall of water) → Gate (from behind Mom:
you run for her gate, "Take my hand! I got you, I got y—") → Reach (your eyes: your hand reaches for hers; the wave's shadow falls) → Hit
(slow motion, wide: the wave comes down between you) → Under (your eyes: tumbling under the water, muffled, bubbles,
junk) → Surface (you gasp up in the rain; the RESCUE boat carries Mom away: "No— NO! Turn around! My girl's/boy's/baby's out
there!") → Drift (crane up: you on a floating door, carried out to sea; strings; fade to black). Then "One year
later", the raft (Captain Lou: "...Ah, shoot, Lou." — he throws you aboard, out cold — "She's been callin' every night, kid. Somebody oughta answer."), the title and the wake-up. About 69 s (the radio call carries the why). Mom's radio call (trimmed 2026-12-13, 13.5 s -> 9.5 s): "...It's me again. Day three sixty-five. I still have your blue blanket. Last boats go in a hundred days. I'm not leaving without you. ...Come east." (lines: docs/voice-lines-opening.md; the in-game voice speaks the Say text, so it follows the trim). As Lou sails off, a red glowing lure and a dark shape slide by in the water and sink: the Glowjaw, shown, never named (the first hint of what lives in the sea). The wave is a towering curled wall (about twice the tallest condo) and everything in its path reacts: palms bend, small trees and weak houses go, strong buildings stand with water bursting from the windows, cars and the ice cream truck are carried, Mo is swept away.
Golden sunset light is a film choice (the dated logs still say 2:14 pm; decisions.md).

1. **Wide: the town** (1:50 pm, warm "memory" colour). Palm Street down to the beach, the Deepwell rig far out at sea.
   "Sunny Bay. A happy, sunny town."
2. **Medium: the beach walk.** You walk the promenade; a balloon vendor holds his bunch, a girl holds hers by the string,
   a jogger, a sunbather, a family at a cooler. "Everyone was out by the beach."
3. **Close-ish: Palm Street** (2:10 pm). You turn up your street, Mom waves from the porch far down it. "Mom was
   waiting for you at home." (sets up the goal before the danger)
4. **The quake** (2:14 pm). Everything shakes, you stumble, the vendor lets go and the balloons fly up (now they float
   for a reason), the rig's flare bursts out at sea. "Then the ground shook. Hard."
5. **Close: the alert** (2:15 pm). Your phone alarm, you look back at the sea. "Big wave coming! Get to safety now!"
   **The cast** (the same people you find later at sea, so rescuing them means something): Rosa sells balloons and
   waves at everyone; Grandpa Joe films the rig from the rail; Coach Dale is on his beach run; Nurse June sunbathes on
   her day off; Mo laughs in his ice cream shop door with two friends; Hank drives down Palm Street; little Max shows
   off his red balloon. At the quake a friend drops her ice cream, Hank swerves and jumps out of his car.
   **How they look** (Studio AI actors in `ReplicatedStorage.CutsceneActors`, the same models stand at their camps at
   sea): Max, 8, messy brown hair, freckles, red star t-shirt, denim shorts (his name floats over his head until the
   wave shot); Rosa, yellow sundress, white apron, straw hat; Grandpa Joe, white beard, bucket hat, fishing vest,
   plaid shirt, boots, camera; Coach Dale, red tracksuit, white headband, whistle; Nurse June, teal scrubs, blonde bun;
   Mo, pink striped shirt, apron, paper hat; Hank, red cap, mustache, blue work shirt. Cars: Hank's pickup, Mo's ice
   cream truck, a sedan and an SUV (Studio AI meshes). The town has plaster shops with striped awnings, flower boxes,
   brick bases, tile roofs, a pier, benches, a bus stop, hydrants and street signs.
5b. **The push** (2:16 pm, aftershock; high, from the sea end of Palm Street). Max froze in the road; Hank's empty car
   rolls at him; Coach Dale runs in and shoves him clear. Max tumbles onto the sidewalk; his balloon shoots off, then
   slowly floats up over the town. Dale checks on him and they run. "Coach Dale pushed a kid out of the way!"
6. **Tracking: run home.** The camera runs beside you up the street; a car swerved and stopped, people run past it.
   Everyone runs the same way on screen (180° rule). "Everyone ran home to their family."
7. **Over the shoulder: the wave.** You look back, the wall of water comes up the street behind the runners.
   "Then the sea came up the street."
8. **Mom's porch.** Mom and your little brother reach out from the porch as you run to the gate; the wave hits and
   sweeps you away. "The wave pulled you and Mom apart!"
8b. **The rescue boat** (2:18 pm; Mom's story, 2026-12-12). The beach lifeguards' orange RESCUE boat rides the flood
   up Palm Street; Mom and your brother are on it, Mom pointing back to where you were. "A rescue boat pulled Mom out!"
9. **Black card.** "One year later" / "The sea never went back down."
10. **The raft** (rewritten 2026-12-10, brother A: "a person on the boat throws the avatar on the raft while
    unconscious"). You lie limp on the back deck of a rescue boat; the radio plays **Mom**: "It's Mom! Boats leave day 100. Sail
    east!" The rescuer picks you up, says "This raft is yours. Go find Mom!" and tosses you onto the empty raft. You land
    flat and out cold; the boat leaves.
11. **Black card.** "Survive 100 days · Find your family (sail east to the Last City) · Find the missing people (they
    will help you)".
12. **Wake up.** Your eyes blink open on the raft (first person), then the goals card starts: "GOALS 1/12".
Why the rescuer leaves you: one year after the flood the boats are full and save who they can; a raft and a direction
is all they can give. It matches the radio: the Last City is real and east.

**The comic board** (2026-12-10): at the Dock a comic pops up the first time you open the game (like the hits' "what
happened" boards; reopen it at the news wall). Four press photos (new 2026-12-13, Blender stills): the Deepwell rig
drilling at night with the Hollow's glow in the sea round it / March 14: the sea up to the windows of a Sunny Bay street /
at night in the glowing water, a floating crate opens its eyes / dawn: the lifeguards' rescue boat takes Mom and your
little brother east past the water tower toward the Last City; the last boats leave on day 100. It is the short version
of the opening movie, for kids who skip it.

**Goals to beat the game** (2026-12-10, `Config.OBJECTIVE_STEPS`): 12 steps in order, the first teach the loop, the
last are the run's big goals: net planks, feed the fire, craft a rod, catch a fish, build a floor, survive the first
night, fire level 3, find the missing board, find 5 places, beat Big Sal, beat Shellback, survive 100 days.
What it answers: what happened (the Deepwell rig, a quake, the sea came up and stayed), why it matters (your family is
lost somewhere out there), what to do (sail east to the Last City, survive 100 days).

**Staging lessons** (film-craft guides on blocking, coverage and screen direction, 2026-12-09):
- Go wide → medium → close: show the whole place first, then the people, then one face; the viewer always knows where
  they are before something happens.
- Every actor has a reason to be there and a job (vendor sells balloons, jogger jogs, Mom waits on her porch). Props
  are held or placed, never floating; a thing only moves when the story moves it (the quake frees the balloons).
- Keep screen direction: in the run-home shots everyone runs the same way across the frame (180° rule); shots looking
  straight down the street are the neutral "reset".
- Set up the goal before the danger (Mom on the porch in shot 3), so the run in shots 6-8 means something.
- Motivated camera: the camera moves only with the action (tracking the run, over the shoulder to the wave); still
  shots are for calm moments.

### Mom's story: the big why (A-AI 2026-12-12, brother A: "Mix 1 and 2"; tasks item 28e)
**What happened.** On flood day the wave split you from Mom at your gate. The beach lifeguards' rescue boat pulled
her and your little brother out of the water. You were swept away (a year later Captain Lou finds you and gives you
a raft). Mom's boat went east, stopping at places across town to pick people up, and ended at the **Last City**. At
every stop Mom left something for you, in case you were alive and came looking.
**Why it matters (why day 100).** The Last City's rescue boats take the people there on to dry land far away. **The
last boats leave on day 100.** Mom will wait for you until then. That is the run's 100 days: reach the way east
(past Iggy Rex at the water tower) before the boats go.
**What to do.** Survive, build, sail east. Her voice on the radio checks in as you go (she calls from Juno's radio
room) and gives the "why" of some first jobs. Her trail through town is a goal of its own.
- **Opening:** shots 8, 8b and 10 above. 40 s in all, the same as before (other shots trimmed by half a second).
- **Mom's calls** (`Config.MOM.Calls`, spoken by the `Mom` voice: warm UK woman over the radio). They replace a few
  kid tips with the same "why", once each: first night ("Night now. Stay by the fire, my {kid}!"), fire, rod,
  eat your fish, new places ("Find new places. I left you signs!"). Story words ({kid}) follow the player's story voice.
- **Mom's trail** (`Config.MOM.Trail`): 6 places, one keepsake each, shown when your crew reaches the place:
  Palm Street: a note with a heart on your door. Sunny Bay Pier: her scarf tied to the rail. Sunny Bay Clinic: a
  photo of you two. Seabreeze Hotel: a sign she painted on the roof, "MOM WAS HERE ❤". Sunny Bay Mall: her sun hat.
  Sunny Bay Fire Station: your house key. Each find: a paper card with the thing, one short radio line from Mom, a
  ship's log line, and the ❤ count in the goals bar (top right) goes up (❤ 2/6). All six: "You found them all! I'm so
  proud!" With a crew: the same; each of you hears your own mom (the trail counts for the whole raft).
- Not built yet: the keepsakes as real props you pick up at each place (needs placing in Studio), and a Mom scene at
  the Last City / the day 100 win.

## 2. Who's on the radio
- **The Last City**: one dry city behind a seawall, far east. Its radio repeats: "We are dry. Sail east. Five
  hundred days." (intro, third shot).
- **Mom** (from 2026-12-12): your mom, safe in the Last City since flood day. She calls on Juno's radio now and
  then (Mom's story above). Warm, short, always about you.
- **Juno, the radio operator.** The main voice of the Last City players ever hear. Calm, tired, a bit funny. Reads
  the broadcasts at each harbor (`STORY_RADIO`), always dated ("Radio log · day 101"). Her mother was a Deepwell
  engineer; Juno learns what the company did at the same time as the players (Act IV) and says it on air (Act V).
  Never seen until the ending.
- **Other crews.** Real players. The story never makes them good or bad; Blood Tides make them dangerous.
- Bottles from before the flood (BottleService) are small side stories from ordinary people, dated by flood day.

## 3. The five Acts
Each Act = 100 days, one region, ends with a **landmark boss** and then the **harbor** behind it (a safe stop). Surviving day 100 (the Act I
boss) = **you win**; crews can keep going to 500 for the rest of the story (design.md §1).
Order of regions from ideas.md #5: suburbs → downtown → airport → port → Last City.

| Act | Region | What the player learns (radio at the start + clue on the boss) | Landmark + boss at the end |
|---|---|---|---|
| I | Drowned suburbs: roofs, a water tower, a school | Intro: dated alert (quake at the Deepwell site), news clip ("driftwood that moves"), Last City radio. Boss clue: the scoreboard is stuck on MARCH 14; a Deepwell crew badge floats up when it sinks | Stadium → **Shellback**, the scoreboard crab |
| II | Downtown: towers, some still with power | Radio day 101: mimics copy what they see and came up from the Deepwell hole; they love heat, and the power station still hums. Boss clue: a Deepwell tag (the station powered the drill) | Power station → **The Lineman**, a changed power worker |
| III | Airport: runways under water, a control tower | Radio day 201: the eastern harbor went quiet; "if you see their lights, they are not ours". Boss clue: a flight log, the last planes flew the Deepwell crew east | Control tower → **The Beacon**, a giant anglerfish |
| IV | Container port: cranes, stacked boxes, red tide at night | Radio day 301: crews are taking from crews. Boss clue: in the hull, the seawall plans dated a year *before* the flood (the company knew) | Container ship → **The Harbormaster**, a changed captain |
| V | The approach: the seawall and the Last City | Radio day 401: Juno says the truth on air and opens the gates to every crew; the first mimic waits under the harbor | The seawall gate → **The Mother**, the first Hollow creature |

## 4-up. Boss upgrade plan (A-AI 2026-12-10, brother A: "make better bosses compared to popular games, can change story a bit"). BUILT 2026-12-11 (brother A: "yes for better bosses plan"): 1 as the church bell x3 (Scoreboard) and the water tower siren (Iggy); 2 (Scoreboard now 3 phases, ANGRY! shake); 3; 4; 5 (Scoreboard only, ★ in the log, no trophy model yet); 6. Not built: footballs/falling lights as new attacks, HOME 1 · AWAY 0 board flip
What the hit games do that ours don't yet (study-99nights.md, played.md, the boss videos), and what we change:
1. **You call the boss yourself, any day** (99 Nights summons its bosses by doing things; our rule "nothing is locked").
   Each lair has one thing to do that wakes it: Shellback wakes when you **switch the stadium scoreboard back on**
   (find 3 fuses in the drowned locker room, plug them in at the stadium); Big Sal when you **knock on his door 3 times**.
   Story why: Hollow creatures sleep until something lights up or makes noise (mimics already love light, §0). Day 100
   still brings Shellback to you if you never went.
2. **Three phases, each looks and plays different** (the hits' bosses change at 2/3 and 1/3 health): a 2-second roar,
   camera shake and a new look each time. Shellback: phase 1 floodlight + claw; phase 2 the scoreboard cracks, it
   starts **throwing footballs** (red circles rain on the deck); phase 3 **angry red**, attacks 30% faster and the
   stadium lights fall into the water around the raft (edge tiles splash).
3. **Bigger, clearer hit moments:** when the weak spot opens, a huge bouncing "HIT!" arrow over it, slow-motion flash on
   each hit, the boss staggers and shouts. Kids always know when to swing.
4. **Helpers join the fight:** rescued helpers on the raft cheer and do one small thing (Nurse June heals once a phase,
   Coach Dale throws a ball at the weak spot). Rescuing people makes bosses easier.
5. **Rematch for more:** after a win, the boss can be woken again as ★★ then ★★★ (harder, faster, more loot), like the
   strongholds' "harder each clear". Each star gives a trophy for the raft (Shellback's floodlight becomes a raft lamp).
6. **Loot fountain** on the win: the chest bursts and items fly out onto the deck to grab (not just numbers in the bag).
Shellback's story tweak: the scoreboard still reads MARCH 14 (flood day); switching it on is what woke him, and when he
sinks the board finally flips to **HOME 1 · AWAY 0**: the town's last game, won.

## 4. Bosses (redesigned 2026-12-09, brother A: "monsters, creatures, deformed mutated humans; creative, all ages")
Common rules for all five (so A-AI can build them the same way):
- The fight starts when a crew's raft reaches the landmark at the end of its Act. Boss intro cutscene for the whole
  crew first (`CutsceneService.PlayForCrew`): big reveal + the boss's name in huge letters, Skip allowed.
- One boss per crew, at the crew's own raft. No Blood Tide raids on a crew in a boss fight.
- **Telegraphs:** every attack shows a warning first (red circle or strip on the deck, a sound, ~1.5–2 s).
- **Weak spot:** it glows after one of its attacks; hit it (V). Players learn: dodge, then hit.
- **Same boss for 1–4 players** (decisions.md: a full crew just wins faster). Target 2–3 minutes for a full crew.
- **Losing:** everyone down = the boss backs off, the crew wakes on the raft at half health, tries again soon.
- **Big, readable, a bit funny:** one clear silhouette, bright glowing weak spot, a name card, a sound kids can copy.
  Changed people turn back when beaten (a relief moment, not a death); creatures sink back into the deep.
- **Reward:** a big crate, a log entry, and the way to the harbor opens.

### Act I — Shellback, the scoreboard crab (drowned high-school stadium) · day 100 = the win
- **Look:** a giant hermit crab that grew in Hollow water and took the stadium's **scoreboard as its shell**. The
  score lights still blink on its back (stuck on MARCH 14), two floodlights are its eye stalks, one huge claw.
  Barnacles, orange-red shell, goofy angry eyebrows.
- **Attacks** (same as the built fight, new look): **Floodlight stare** (eye stalks lock on one player, red circle
  follows 2 s, then a hot beam); **Claw slam** (red strip, the claw slams across the raft and breaks pieces);
  **Halftime** (it rattles the scoreboard and 2–3 mimics, its little helpers, climb out).
- **How to win:** after a Claw slam the claw is stuck in the deck ~4 s and the **soft glowing joint** shows: hit it.
  Three hits = it pulls back into its shell and sinks.
- **Clue:** a Deepwell crew badge stuck to its shell floats up when it sinks.
- **Arrival (A-AI 2026-12-10, brother A: "when a boss arrives make a cutscene where it attacks a dolphin mid air on its
  way to you; it can come on bigger transportation only for the boss, can't be found or used, but you can get on it to
  attack enemies").** Shellback rides in on a broken-off piece of the stadium (bleachers and all), its own "boat": no
  player can find one or steer it, but you can jump onto its bleachers to fight from there. First shot of the intro:
  dolphins leap across in front of it, the giant claw swings down and swats one out of the air; the dolphin tumbles,
  splashes, pops back up and swims off fast (scared, not hurt: all ages). Caption "It swats a dolphin out of the air!".
  What it answers: what just happened (something huge and angry is coming), why it matters (that claw hits hard), what
  to do (next shots: dodge red, hit the glowing boxes).
- **Then:** "YOU WIN! 100 DAYS" — KEEP GOING / BACK TO DOCK. Juno: "You made it. The Last City is real. Sail east."

### Day 100 boss: Iggy Rex, the lizard-man crab (A-AI 2026-12-11, brother A: "giant lizard 100", "mutated with human", "and crab"). BUILT 2026-12-11 (brother A: "Yes, build it"); not built: visiting the tower before day 100, the catwalk, the Iggy statue; the Scoreboard comes on day 50 (decisions.md)
**Who it was:** **Rex Marlow**, the Deepwell pipe foreman (orange hard hat, Deepwell vest). On flood day, March 14, he
went into the big drainage pipe that runs from town out to the Deepwell site to shut its valve and stop the sea coming
up. The pipe filled with Hollow water with him inside, together with the iguanas sheltering in it and the crabs that
crawled in after the wave. A year in that water mixed the three of them: Rex is now a house-sized **lizard-man with
crab parts**. Townspeople nicknamed the thing on the tower "Iggy Rex" from the name still on his hard hat.
**Why he is the day 100 boss:** he climbed the **Sunny Bay water tower**, the tallest dry thing in town, right where the
boat channel leaves town to the east, and he snaps at anything that tries to pass. He is the last thing between you
and the way to the Last City. He fits the other mutants (the Soggies are changed people, §Mutants): the Hollow water
changes whatever it soaks, and he is the worst case.

**Where:** a new area `Map.Act1.WaterTower` (claimed on the channel before building): the town water tower at the east
edge of Sunny Bay, standing in a flooded roundabout, with its round catwalk 25 studs up and the "SUNNY BAY" tank on top.
Your raft parks beside the tower base; you fight from your raft and can jump onto the catwalk (like Shellback's
bleachers). Tag `Landmark`, `Act = 1`, `BossId = "Iggy"` (BossService finds it the same way as the stadium).

**When (nothing is locked):** at dawn of day 100 the tower drifts in to your raft and the fight starts (today's
harbor flow). Any day before that you can sail to the tower and poke it awake; it is just as strong as on day 100, so
early is very hard, not locked. Beating it is the run's win whenever it happens.

**Look (lizard + human + crab, one clear silhouette):** a giant bright green iguana body that stands up like a man
(human arms and shoulders, his torn orange Deepwell vest and the dented orange hard hat still on his head, a bushy
moustache), orange crab shell plates down his back instead of spikes, and **one huge red crab claw** for a right hand;
a long lizard tail wrapped round the tower, a big orange throat flap, goofy yellow eyes. Chunky and funny, not
scary-gross: all ages. Studio AI `generate_mesh`
at 16000-20000 triangles + `generate_animation` (idle tail swish, roar, tongue flick, climb). The weak-spot parts stay
real tagged parts on top of the mesh.

**Intro cutscene (~8 s, whole crew):** 1) wide: gulls sit on the water tower; the tower's "legs" move, it is a tail.
2) close: a hard hat rises over the tank, then the lizard face under it; he licks his eye, snaps his crab claw and
roars; the gulls fly off (scared, not hurt). 3) name card **IGGY REX**, caption "Half lizard, half crab... half man?!" 4) over your shoulder at its throat: "Dodge red. Hit the
glowing throat!". Answers: what happened (a giant lizard on the tower), why it matters (it blocks the way out), what to
do (dodge, then hit the throat).

**Fight (3 phases, each 1/3 of its health; it only goes for players, never the raft: BOSS_HITS_RAFT):**
- **Tail Sweep:** a red strip across the deck for 1.5 s, then the tail swings low across it. Jump over it or step out.
- **Claw Snap (crab):** a red cone in front of him for 1.5 s, then the big claw snaps shut across it. Step out to
  the side.
- **Tongue Grab (lizard):** a red circle follows one player for 2 s; the tongue shoots out. If it catches you, you are pulled
  toward its mouth; crewmates hit the tongue 3 times to free you, or it spits you into the sea (swim back, no death).
- **Throat Puff = the weak spot:** after each Tail Sweep it puffs its orange throat flap; it glows with a big bouncing
  HIT arrow for 4 s. Hit it. Each phase needs a few hits (health scales with crew size, 1-5 players).
- **Phase 2 (2/3 health): Tower Shake.** It climbs up and shakes the tower; coconuts and tank bolts fall on red
  circles. Little iguanas (our existing iguanas) climb onto the raft to bother you.
- **Phase 3 (1/3 health): Sunbath.** It turns red from the sun, moves 30% faster, and roars before each attack.
- **Lose:** everyone down = it climbs back up and naps; you wake on your raft and can try again (today's rule).

**When you beat him:** the Hollow water wears off and the mix comes apart: a normal small iguana and a crab drop off
and scurry into the sea, and **Rex** is left sitting on the catwalk, a tired man in his hard hat. A relief moment,
nobody dies (changed people turn back when beaten, §4 rules). He hands you his **Deepwell crew badge** (the Act I clue
moves here from the Scoreboard) and says one line: "We drilled too deep. Get to the Last City and tell them." Captain
Lou picks him up to take him east (Rex comes back in Act V as a witness).

**What it drops:** the win Pearls (PEARLS_WIN_BONUS), a loot fountain of the items we already have (planks, scrap,
food, no new item kinds), and one raft trophy: an **Iggy statue** decoration for your raft (shows you won day 100).

**Then the stay or leave choice** (the captain picks; today it is only a card):
- **LEAVE (keep going east):** cutscene ~6 s: your raft sails through the open channel past the empty water tower,
  the sun comes up ahead, Juno on the radio "You made it out. The Last City is real. Keep sailing east!", card
  "ACT II: DOWNTOWN". Then day 101 goes on.
- **STAY (back to the Dock):** cutscene ~6 s: Captain Lou's boat tows your raft home past Sunny Bay; the helpers you
  saved wave from your raft; caption "Sunny Bay is safe. For now." Then you are back at the Dock with your Pearls and
  wins, and a new run can start.

**Where the Scoreboard goes:** it stays at the stadium as a **mid-game boss** you can wake any day (switch the stadium
scoreboard back on, §4-up idea 1). Same fight, the "6 7" egg stays. Beating it no longer wins the run: it gives Pearls,
a crate and its own raft trophy (its floodlight becomes a raft lamp). Changes when built: Config `RUN_GOAL_BOSSES`
gets "Iggy"; the stadium fight starts from its own switch instead of the day 100 harbor; the win (SaveService
onBossBeaten) listens for Iggy; the Codex row "Shellback: beat it to win" changes to Iggy.

### Act II — The Lineman (drowned power station) · day 200
- **Who:** Ray, the power station's lineman, stayed behind to keep the lights on and lived in Hollow water for
  months. Now a tall, thin eel-man: blue glowing skin, fins on his arms, his hard hat grown into his head, power
  cables wrapped around him like vines, sparks when he moves. Mumbles "keep... the lights... on".
- **Attacks:** **Live wire** (a sparking cable sweeps across the deck: jump it); **Shock the water** (stay off the
  raft's edge pieces); **Spark drop** (a tile crackles red for a few seconds).
- **How to win:** after he shocks the water he leans on the transformer to rest; hit the **glowing fuse on his
  chest**. Three hits = the glow fades, Ray turns back, says "...thanks", floats away on a buoy.
- **Clue:** his badge: "Deepwell Power Supply". This station powered the drill.

### Act III — The Beacon (drowned airport control tower) · day 300
- **Look:** a giant Hollow **anglerfish** living inside the control tower. Its lure is a warm "harbor light" (the
  radio's "if you see their lights, they are not ours"). Big underbite, tiny eyes, rows of glowing dots.
- **Attacks:** **Lights out** (screen goes dark, only the lure glows: don't walk toward it); **Gulp** (a jet-bridge
  tongue grabs the raft and pulls it in); **Runway spit** (glowing balls that burn deck tiles).
- **How to win:** when it pulls the raft in, its mouth is open: hit the **lure's stem**. Three hits = it swims down.
- **Clue:** a flight log in the tower: the last planes flew the Deepwell crew east, to the Last City.

### Act IV — The Harbormaster (container ship at the port) · day 400
- **Who:** Captain Mara Juno, the port's harbormaster and **Juno's mother**, a Deepwell engineer who went back to
  check the hole. Changed by the Hollow into half octopus: tentacles instead of legs, coral growing on her coat,
  captain's hat, glowing eyes. She guards the container ship like it's still her port.
- **Attacks:** **Crane swing** (a tentacle drops a container on the deck, red square); **Cargo** (opens a container,
  mimics pour out); **Horn blast** (pushes players toward the raft edge: hold on in the middle).
- **How to win:** dropped containers have a **glowing lock**: break them, then hit her **glowing coral heart**.
  Three hits = she turns back, recognises the radio: "Juno...?" Juno on the radio, crying-happy.
- **Clue:** in the ship: the seawall plans dated a year *before* the flood. The company knew.

### Act V — The Mother (the seawall gate of the Last City) · day 500, the true ending
- **Look:** the first Hollow creature, huge and ancient: a whale-sized, glowing deep-sea shape with a face like a
  calm old turtle and a hundred little lights. Every mimic is her young. Not evil: she wants to go home, down the
  capped hole under the harbor.
- **Attacks:** **Big wave** (telegraphed from the horizon: stand in the middle); **Call the young** (mimic swarm);
  **Memories** (one attack each from Shellback, the Lineman, the Beacon, the Harbormaster, a short best-of).
- **How to win:** Juno opens the 3 floodgate pumps one by one ("Now! Pump two!"); each pump opens a path down; hit
  her **glowing guide light** to lead her toward it. Three = the Mother goes home under the city, the water calms.
- **Then:** the gate opens: ending cutscene, the true ending, rewards that carry over.

## 4a0. Big Sal's comeback (brother A 2026-12-09: "some come back after health goes to 0 and regenerate, orange health")
Why it makes sense: Sal's water tank is what keeps him going (the flood water changed him like the others). The first
time his health hits 0 he drinks from the tank: a short cutscene ("Sal drinks from his water tank...", then "He's back
up! Hit the valve again!"), he glows orange and his bar fills orange to 60%. He is angrier and attacks faster. The
valve still works: hit it again to beat him for good. Lines: "Not yet, kid!", "I'm not done!", "Just one more sip...",
rare "The water says I stay!".

## 4a. Boss voices (brother A 2026-12-09: "each boss gets its voice, personality, reaction sounds, 2-4 lines, the 4th usually rare")
Every boss talks out loud (Roblox text-to-speech, from the boss, heard nearby) and the line shows as a caption.
Each moment has 2-4 lines; lines 1-3 are picked at random, line 4 is rare (about 1 in 8). Short, kid-safe, a bit funny.
Code: `src/shared/BossVoices.luau` (all lines), `BossVoiceService`.

- **Big Sal, "the Super"** (tired, grumpy, protective dad of the building; deep, slow voice). Wake: "Hey! Those crates
  are for my people!" / "Nobody lands on my roof!" / "You kids again?" / rare "I fixed every pipe in this building...
  and THIS is the thanks?". Attack: "Take out the trash!" / "Cool off!" / "Heads up!" / rare "Pressure's up!". Hurt:
  "Ow! My valve!" / "Hey, that's city property!" / "Rrrgh!" / rare "I'm calling the landlord!". Low: "I can't... let
  go..." / "Just a little more water..." / rare "Mama always said I was stubborn.". Beaten: "I just wanted to keep
  them safe." / "Take the crates. Take care of them." / rare "Tell the kids on the third floor... I'm sorry.". Player
  down: "Stay down, kid." / "Told you." / rare "Somebody get that kid a towel.".
- **Shellback, the scoreboard crab** (Act I). The crab can't talk; its scoreboard shell still has the stadium
  announcer's speaker, stuck on game night, crackling old lines (retro voice). Wake: "Welcome to the Sunny Bay
  Sharks home game!" / "Please rise for... for... BZZT" / "Kick-off in three... two..." / rare "Tonight's attendance:
  ...one crab.". Attack: "FLAG ON THE PLAY!" / "Here comes the blitz!" / "HALFTIME SHOW!" / rare "Concessions are
  now... closed. Forever.". Hurt: "Fumble!" / "Ouch, that's a penalty!" / "Timeout, timeout!" / rare "Ref! REF!".
  Low: "Two-minute warning!" / "The Sharks are... losing..." / rare "Final score... unknown.". Beaten: "Game over.
  Drive home safe." / "That's the final buzzer!" / rare "Thanks for coming. Please... find the exits.". Player down:
  "Sacked!" / "And he's down!" / rare "Somebody check the injury report.".

## 4a1. Voices and the player's story voice (A-AI 2026-12-12, brother A: "voices in game, clear, high quality, clean; auto detect if the avatar is female or male so story voices and story adapt")
Every spoken line in the game uses one voice system: `src/client/Voice.luau` (Roblox text-to-speech, mixed like a
voice-over: mud cut, presence lift, compressor, a touch of room outdoors and for bosses, a radio band-pass + grit for
Juno, the news and alerts; music and loud effects dip while a line plays; one line at a time, story first).
Who speaks: cutscene captions (the speaker line picks the voice), the intro panels and radio cards (Juno), bosses
(`BossVoices.luau`, now from the boss in 3D), rescued helpers' and turned-back townsfolk's speech bubbles, Old Gus.
The cast (voice, pitch, speed, chain) is `Config.VOICES`; the reasons are in `docs/decisions.md` (2026-12-12).

**The player's story voice.** Each player has `StoryVoice` = "F" (girl), "M" (boy) or "N" (neutral). The player picks it in
⚙️ Settings (👧 👦 🧒; tap again = automatic). Automatic = a careful guess on the server from the avatar's body part names
("Woman - Torso", "Man - Torso", "Stylish Female"...): whole words only, anything unclear = "N". The guess is never shown.
It changes: the narrator's voice (UK woman / UK man / the friendly host voice), the player's own voice for lines spoken
as "You", and the story words in captions and lines: `{they}` `{them}` `{their}` `{kid}` -> she/her/her/girl,
he/him/his/boy, they/them/their/kid (`Config.STORY_WORDS`, `src/shared/StoryWords.luau`). Lines say "you" whenever
they can; the tokens are for lines *about* the player ("I'll tow you home, {kid}.", "Somebody check on {them}!").

**For other branches (new bosses, events, NPCs):**
- Say a line: `Voice.Say(cast, text, { priority = 3|2|1, at = part?, interrupt = bool?, maxWait = s? })` from a client
  script (`require(script.Parent.Voice)`). cast = a `Config.VOICES` key, or "Narrator" / "Player".
- A new character: add one line to `Config.VOICES` (VoiceId, Pitch, Speed, Preset). A cutscene shot whose speaker name
  matches the key (spaces dropped) is voiced by it automatically; otherwise the narrator reads it.
- A new boss: `BossVoices.Bosses.<Key>` already works (its VoiceId with the "Boss" chain); add `Boss_<Key>` to
  `Config.VOICES` to tune it.
- An NPC bubble: name the BillboardGui "SayBubble" and give the model attribute `VoiceCast = "<cast>"`.
- Captions you show yourself: `Voice.Fill(text)` fills the story words. Keep lines 6-8 easy words.
- Text-to-speech is rate-limited by Roblox (about 6 lines a minute per player in the whole game): story lines always
  try, small talk only when there is room; repeated lines are kept loaded. The caption always shows.

## 4b. Biome bosses (optional; AI draft 2026-12-09, brothers change anything)
Brother A: two kinds of bosses. Story bosses (above) come on the day marks. **Biome bosses** live in a landmark of
each biome, can be fought whenever the crew dares, and need **jobs** first; harder = more jobs = more days.
All are Hollow-changed animals, funny-scary, no gore; they swim off when beaten and leave a trophy for the raft.
| Biome | Biome boss | Jobs first | Trophy |
|---|---|---|---|
| Suburbs | **Fin**, a pool shark circling a flooded backyard pool | 1: craft a Net | Shark-fin flag |
| Downtown | **Neon**, a giant glowing jellyfish wrapped around a neon sign | 2: craft Rubber Gloves, find the sign's switch | Neon lamp |
| Airport | **Baggage**, a creature made of lost suitcases on the carousel | 3: find 3 luggage tags around the terminal | Suitcase chest (extra storage) |
| Port | **Rusty**, a giant lobster living in a crane cab | 4: craft a Harpoon, find bait, light 2 crane lamps | Lobster-claw figurehead |
| The approach | **The Keepers**, two changed lighthouse keepers (they turn back) | 5: light all 5 beacons along the seawall | Lighthouse lantern |

### Fin, the backyard pool shark (Act I biome boss; built 2026-12-11, FinService)
- **What happened:** the surge on day 1 pushed sea water up Palm Street and over the Marlowes' backyard fence. A young
  bull shark came with it (bull sharks really swim up rivers and into flooded streets after hurricanes; the evidence in game: when his
  fight starts, the Ship's Log gets the old day-3 radio warning, "Bull sharks in flooded streets. Stay out of standing
  water." (Config.FIN.RadioLog)). The water
  went down a little and left him in the pool, the one warm, glowing, quiet place he could find. Hollow water turned
  him big and very bright, but not mean: he thinks the pool is his stage. The neighbour kid painted the sign on the
  lifeguard chair: "NO SWIMMING! SHARK IN POOL". The kids named him Fin.
- **Why it matters:** he is the easy first water fight. He teaches the two things every water boss later needs: watch
  the tell (he turns to you, a red strip and a white water bulge), and use your Net. He also guards loot the Marlowes
  left on the patio.
- **What to do:** walk or swim up to the pool (his intro plays: "Ta-daa! I'm Fin! My pool!"). Dodge his charge lane,
  the tail-slap wave at the rim, the flamingo float he shoves and the bubbles where he will jump out. Throw the Net
  (slot 1) on him: he thrashes, rolls belly up by the rim and his pink gill glows. Hit it from the rim (or dive a
  little; bubbles round him give you air). At two-thirds and one-third health he sulks into the deep end, then comes
  back faster.
- **Beaten:** dizzy, belly up, he drifts to the deep end and stays there. The crew gets loot and the Marlowe kids' pool
  flag (the Shark-Fin Flag trophy for the raft). Ship's Log: "Palm Street pool. Fin the shark: beaten!"
- **Personality:** a cheerful show-off: tail waves, spins, "Watch this!". Hurt pride, never cruel ("I'm not crying,
  it's pool water!").

### Big Yellow, the school-bus hermit crab (Act I biome boss, Sunny Bay Bus Yard; A-AI draft 2026-12-13; the boss OK'd it 2026-12-13 "yes but blender realistic a bit shiny texture not smooth"; BUILT 2026-12-13 a/big-yellow: BigYellowService, BigYellow.client, art/blender/scripts/real/bigyellow.py)
- **What happened (the true story):** on March 14 every school bus drove the kids to Deepwell's Fun Day on the pier and
  came back empty (the route board: "ALL BUSES → PIER · back by 5!"). The water came up that afternoon and the buses
  stayed parked in their two rows, half under water. Hermit crabs came ashore with the surge, thousands of them (real
  after Gulf storms; the evidence in game: a day-2 radio note in the Ship's Log, "Fish and Wildlife: crabs and other
  sea life coming ashore in flooded streets. Leave them be."). One of them drank Hollow water and kept growing. A
  hermit crab has a soft belly and has to move into a bigger shell every time it grows; this one outgrew cans, then
  buckets, then a trash can, then a car door... until the only shell left big enough was **Bus 7**. It crawled in
  through the back emergency door and now wears the whole bus. The kids on the roofs named it Big Yellow.
- **Why it only comes out after dark:** hermit crabs hide by day and look for food at night (true of real ones). By
  day Bus 7 just sits in its row with the doors shut, a little snore through the windows and fresh drag marks in the
  mud: it has moved since yesterday. Poke it by day and it only honks and pulls in tighter. At night the headlights
  come on (its two eyes on stalks poke out through the empty headlight holes), and it goes looking for food.
  Nothing is locked: the bus is there from day 1, it is just asleep until dark.
- **The clues (believable, no reading needed to get it):**
  - **Lil Kev** on the Bus Yard office roof, as you pass: "Don't go near the bus yard after dark. Somethin' big lives
    there." (his voice line, wn_kev_bus).
  - An empty parking space in the second row, painted "7", with two deep drag lines leading to where Bus 7 sits now.
  - The dispatcher's whiteboard in the office: "MAR 16 — WHO MOVED BUS 7?? Nobody has the keys." Then "MAR 19 — 7
    moved AGAIN." Then nothing.
  - Big empty "shells" round the yard: a dented trash can, a car door, a kiddie pool, each with crab tracks: it
    tried them all on.
- **Why it matters:** it is the bus yard's guard. It sits on the garage roof stairs, so beating it (or sneaking past
  while it sleeps by day) opens the yard's best loot. Inside Bus 7, after the fight, is the bus driver's clipboard:
  "MARCH 14 · 7:40 AM · ALL ROUTES TO PIER · GAS PAID BY DEEPWELL". The answer: Deepwell paid to get every kid in town
  onto the pier that day. Same trail as the school marquee and Big Lid's "MOVE ALL FUNDS EAST". What to do next: go
  to the pier and find out why Deepwell wanted everyone there.
- **The fight (night only, in the bus yard, kid-safe, every attack shows its tell first):**
  1. **Bus Charge:** the headlights flash twice and the horn honks, a red lane shows on the ground, then it scuttles
     straight down the lane on its legs (they stick out under the bus like a crab's). Step out of the lane.
  2. **Claw Grab:** the front door folds open and one big orange claw reaches out; a red circle fills first. Move away.
  3. **Stop-Sign Spin:** the bus's fold-out STOP sign flips out and it spins round once; a red ring shows. Jump it or
     step back.
  4. **Doors Shut:** at two-thirds and one-third health it hides: all the doors slam, the lights go off, and little
     hermit crabs in bottle caps and cans scurry out of the windows (small, easy hits). It cannot be hurt while hiding.
  - **The weak spot:** after a charge it is out of breath and the back emergency door swings open: its soft, glowing
    orange belly shows in the doorway. Hit it there. Hitting the metal bus just goes *clang*.
  - **Angry at one-third:** the headlights go red, the horn blares, it charges twice in a row.
- **Beaten:** it backs halfway out of the bus, dizzy, honks one sad honk and crawls off to the water in the kiddie pool
  as its new shell (silly, not hurt). The crew gets loot (scrap, rope, a medkit, coins) and the **Bus Stop Sign**
  trophy for the raft. Ship's Log: "Bus Yard. Big Yellow, the bus crab: beaten!" plus the clipboard clue.
- **Personality and voice:** a grumpy homebody who loves its bus. Not words, honks: one happy toot when it finds food,
  an angry BRAAAP before a charge, a sad little honk when beaten. Lil Kev narrates for it from the roof ("It's mad
  now!" / "Hit the back door!" / "It's hiding! Get the little ones!").
- **Look (art-style):** a real yellow school bus, faded and barnacled, "SUNNY BAY SCHOOLS · 7" on the side, rust
  streaks; six orange crab legs under it, the two eye stalks out of the headlight holes, one big claw out of the door;
  the belly in the back door is soft orange-pink and glows a little at night. Bright and fun, never gross.
- **Build notes (later, after the OK):** a Blender model (bus shell + crab, bones for legs, claw, eye stalks, doors and
  STOP arm), ranim clips, a server service like FinService (night-only spawn in the bus yard, the tell → attack → tired
  → weak-spot loop), a short boss-intro cutscene ("Just an old bus... right?" then the headlights come on).

### The update bosses (A-AI draft 2026-12-14, the boss: "build them but for a update"). HELD: all behind `Config.UPDATE_BOSSES.Enabled = false`
Six Sunny Bay places that have no boss yet get one. Shared rules: each has an above-water home with room to fight;
2-3 moves with a tell (red ring/lane fills first), then a tired moment that shows the weak spot; they never raid (they
hurt players, never raft floors); beaten = trophy + a Ship's Log line + one clue; an origin cinematic (3-5 acted shots,
the creature changing on screen, sound, no text cards, eerie never gory, skippable, works muted) plays the first time a
crew comes near, then a short fight intro. Sample look first: Gulp with the new "3D textures" (sculpted depth baked to
normal maps); the others follow once the boss approves that look.

**Gulp, the water-park gator (Splash Cove).** *What happened:* after Gulf hurricanes alligators turn up in pools and
water parks (real). The night of March 14 a gator rode the surge into the Splash Cove wave pool, and the pool filled
with Hollow water from the bay. He drank and drank and grew too big to leave. *Evidence:* the wave-pool sign "POOL
CLOSED · GATOR SEEN · CALL FWC" in marker; a lifeguard's whistle and torn red float tube in his tail crest; giant
claw scrapes up the blue slide; the pool-gate clipboard "MAR 15 gator in wave pool ~6 ft. MAR 18 ~12 ft?? MAR 20 we
left." *Home:* the wave-pool deck and the slide tower stairs (above water). *Origin cinematic:* (1) storm night, the
park sign flickers, a normal gator slides under the gate; (2) underwater, purple Hollow glow seeps in from the bay;
(3) close on his eye opening, plates on his back push up and spread, he swells out of frame; (4) dawn, the slide
tower creaks as a huge tail drapes over it. *Moves:* **Wave Maker** (slaps the pool, a ring wave rolls across the
deck: jump it); **Slide Rush** (climbs the slide, a red lane shows, he rides down it at you); **Death Roll Snap**
(lunges at the nearest player, short red cone). *Weak spot:* after Slide Rush he lands on his back, dizzy: the soft
cream belly. *Beaten:* he slides back into the deep end and sulks with only his eyes out. Trophy: the Splash Cove
"NO DIVING" sign. Clue: the park's water-test log "MAR 14 2:30 PM pool turned purple. Deepwell truck pumped bay
water IN." What next: Deepwell was moving bay water around the town on purpose.

**Pelly, the giant pelican (Shrimp Docks).** *What happened:* the shrimp boats' holds burst in the surge and the
shrimp soaked in Hollow water. A brown pelican ate them all, every day, and grew as big as a van. *Evidence:* empty
holds ripped open; shrimp tails in a nest of nets and buoys on the ice-house roof; the dock board "ICE HOUSE ROOF:
DON'T. JUST DON'T."; feathers as long as oars. *Home:* the ice-house roof (nest) and the dock walk. *Origin
cinematic:* (1) a shrimp boat tips, shrimp spill glowing faintly; (2) a normal pelican lands, scoops a pouchful;
(3) shot from the gull's view: the pelican's shadow grows over the dock each day (three quick dawns); (4) it spreads
wings that cover the roof. *Moves:* **Dive Bomb** (circles high, a shadow grows on the ground, it plunges in);
**Pouch Scoop** (skims low, scoops a player into its pouch, spits them out into the water: no damage past a splash);
**Wing Gust** (flaps, a wind lane pushes players back). *Weak spot:* after a dive its beak sticks in the dock planks:
the glowing pouch. *Beaten:* it coughs up a huge pile of fish for the crew and flops back onto its nest, full.
Trophy: a giant feather. Clue: a shrimp boat log "DEEPWELL PAID US TO DUMP OUR CATCH IN THE BAY MAR 13."

**Putt-Putt, the snapping turtle (Gator Golf).** *What happened:* an alligator snapping turtle from the bayou came
in with the flood and lived under the mini-golf windmill. It grew till the windmill sat on its shell; now it carries
the windmill as its shell top. *Evidence:* the windmill's hole is empty (a crater, "HOLE 9 OUT OF ORDER"); the
course's scorecards chewed; deep round tracks across the greens. *Home:* the raised mini-golf course on the hill.
*Origin cinematic:* (1) a wet night, a small snapper hides under the windmill; (2) its pink worm-lure tongue wiggles
in the dark; (3) the ground cracks, the windmill lifts and tilts as the shell swells under it; (4) the sails creak
round once: it's alive. *Moves:* **Snap** (slow wind-up, jaws open wide, red cone: step aside); **Sail Spin** (the
windmill sails spin, a red ring: duck/jump them); **Golf Ball Burp** (spits old golf balls in arcs, red dots on the
ground). *Weak spot:* after a Snap its jaw sticks in the turf: the pink tongue lure glows. *Beaten:* it pulls into
its shell, the windmill sails stop, a little snore. Trophy: a windmill sail. Clue: a scorecard "PAR 3 · MAR 14 ·
Deepwell Fun Day team" with "RIG 7" as the team name.

**Big Red, the fire-station octopus (Station 1).** *What happened:* a red octopus washed in with the surge and hid in
the hose-drying tower (octopuses squeeze into any gap). Hollow water made it huge; its arms snake through the hoses
and the ladder truck. *Evidence:* the bay doors bent outward; hoses unrolled everywhere, wet; the station log "MAR
14 4:10 PM all units to pier. MAR 15 tower hoses MOVING." *Home:* the station roof and the ladder truck. *Origin
cinematic:* (1) the surge floods the bays, a small octopus squeezes up the hose tower; (2) it changes colour to
hide on the red truck (camouflage, real); (3) a hose coils and turns into an arm; (4) the siren whoops as an arm
yanks the ladder up. *Moves:* **Hose Lash** (a red lane, an arm sweeps along it); **Ink Cloud** (sprays black ink:
the screen darkens at the edges for 3 s, no damage); **Ladder Slam** (lifts the ladder truck's ladder, a red line,
slams it). *Weak spot:* after Ladder Slam its head pokes out of the tower window: the big glowing eye-spot. *Beaten:*
it goes pale, slips down the drain pipe into the bay. Trophy: a fire helmet. Clue: the dispatch printout "DEEPWELL
REQUESTS ALL UNITS AT PIER 1-5 PM. DO NOT RESPOND TO RIG 7."

**Cartzilla, the SuperMart mimic (SuperMart).** *What happened:* the last aid stock in town was piled in the
SuperMart cart corral. A Hollow mimic copied the carts to guard it: now it is a rolling heap of carts with a cart-
return sign for a mouth. *Evidence:* the aid pallets' FEMA stickers; carts chained in a ring; the manager's note
"THE CARTS MOVED ON THEIR OWN. WE LEFT THE WATER. SORRY." *Home:* the store roof parking deck. *Origin cinematic:*
(1) night, the store dark, aid pallets under a tarp; (2) a purple glob slides between the carts; (3) carts rattle and
click together one by one into a heap; (4) the CART RETURN sign opens like a mouth. *Moves:* **Cart Stampede** (it
shakes, carts roll out in red lanes); **Corral Crush** (it rears up and slams, red ring); **Price Gun Spit** (sticky
price tags slow you). *Weak spot:* after a Stampede it has too few carts and the purple core shows in the middle.
*Beaten:* the carts fall apart into a neat row; the aid stock is free (food, water, a medkit). Trophy: a golden
cart. Clue: the aid manifest "SENT EAST BY DEEPWELL: 400 PALLETS. LEFT FOR SUNNY BAY: 12."

**The Keeper, old Walt (Lighthouse).** *What happened:* Walt kept the light on every night after the flood so boats
could find the town. With no rain, he drank the Hollow water from the cistern. It changed him slowly: tall, grey-
green, barnacles on his coat, eyes like lamps, but he still climbs the stairs every dusk. *Evidence:* the keeper's
log (dates, the boats he saw, then shakier writing "light still on. hands feel cold. can't stop."); a photo of Walt
and his dog; the cistern lid open. *Home:* the lighthouse gallery (the balcony round the lamp). *Origin cinematic:*
(1) dusk, Walt (a kind old man) lights the lamp and waves at a far boat; (2) he drinks from the cistern cup; (3) at
the window his reflection changes, a shadow grows taller; (4) the lamp beam turns purple and swings toward the camera.
*Moves:* **Lamp Sweep** (the beam sweeps, a red lane: hide behind the rail posts); **Fog Horn** (a blast, a ring
pushes players back); **Lantern Throw** (throws a glowing lantern, red dot). *Weak spot:* after Lamp Sweep the lamp
must cool: hit the cracked lens. *Beaten (kid-safe, sad-sweet):* the purple fades, Walt sits down, small again, and
smiles; the lamp shines warm and yellow over the bay again. He stays as a friendly keeper. Trophy: the keeper's
lantern. Clue: his last good log line "Deepwell boats went EAST at 2:14 pm. They knew. Keep the light on for the
rest."

**Treasure wreck (Act I, optional, open from day 1; AI draft 2026-12-09):** the *Lucky Gull*, a Deepwell crew boat
that ran supplies to the rig, lies half-sunk and tilted with its stern up, gold spilling from the hold. On the tilted
deck sits a huge treasure chest... which is **Big Lid**, the biggest mimic in Act I: a chest as tall as a door,
purple glow inside, a long tongue, barnacles. It wakes when a raft comes close and snaps at anyone near the gold.
Hit its glowing keyhole (weak spot) to make it spit out its loot and sink. Story clue: the wheelhouse board reads
"RIG SAID DON'T STOP. SOMETHING KNOCKING ON THE HULL." No jobs first, just a tough fight; better loot than night crates.

**Big Lid, the fight (A-AI 2026-12-11, built: BigLidService, Config BIG_LID).**
- *What happened:* on March 14 the *Lucky Gull* was sent out to Rig 7 to bring back Deepwell's pay chest: the rig crew's
  wages in coin and the company's cash, with orders on a tag inside the lid, "MOVE ALL FUNDS EAST". On the way back
  something in the water knocked on the hull (the wheelhouse board). The boat went down by the stern, the crew rowed
  off, and a Hollow mimic crawled into the pay chest. It copied the chest so well it now thinks it IS the chest: it
  guards "its" coins, counts them, burps them up when it is full, sulks when nobody looks at it.
- *How it plays:* from far it is a treasure chest on a wreck with gold everywhere. Step near the gold and it bursts
  open (short cutscene: "Just an old chest... right?" then "MINE! ALL MINE!"). It bites at whoever is by the gold,
  spits coins, and when it gets angry it hops and slams the deck and lashes its tongue (jump over it). Every attack
  shows a red circle that fills first. After each attack it is out of breath with the lid up: its keyhole glows, and
  that is where you hit it. Hitting the wood just goes *clunk*.
- *Why it matters (the answer):* when it is beaten it spits out the pay chest's tag: "DEEPWELL RIG 7 · MOVE ALL FUNDS
  EAST · MARCH 14" (Ship's Log). Deepwell moved its money out on the morning of the Fun Day, before the sea shook:
  they knew. It points the same way as the water tower log (trucks driven EAST) and the rig's "DO NOT RADIO THE TOWN".
- *What to do next:* take the loot (coins, scrap, rope, a medkit) and the trophy, then follow the money east.

**Deep Tides (after day 100):** some nights a big wave of Hollow creatures attacks crews who kept going. Juno warns
on the radio first ("Something big is rising. Hold on.").

## 4c. Water hunters (always around, one kind per region; brother A, 2026-12-09)
"Something in the water like a shark, but not a shark": each region has its own animal, picked by where we are in the
story. They are real animals of this coast, grown bold in the flood (not Hollow monsters, so they are never copies of
the mimics). **Animals never damage the raft (brother A): only enemy raids do.** The deck is safe from them; the water is
where they hunt. The same hunger rule works for every hunter. All ages: no blood; a beaten hunter swims off with stars
over its head.

| Act | Region | Hunter | Why here | How it plays |
|---|---|---|---|---|
| I | Drowned suburbs | **Alligators** | Canals, pools and golf ponds were full of them | Floats like a log with two eyes showing (is it a mimic? a log? a gator?). It never touches the raft: it hunts people in the water. Get close and its **eyes turn red**, then it comes for you. **How hungry it is decides how fierce it is:** a fed gator is lazy (short range, slow, gives up fast); a hungry one sees you from far, swims fast and keeps chasing. Hunger grows with time; throwing it a fish feeds it and calms it. Bonk its nose to send it off. More of them near canals and ponds, few in open water. |
| II | Downtown | **Barracuda packs** | Fast silver hunters that moved into the flooded streets | A silver flash races at the raft in a line: jump or step aside; they steal the fish off your hook. |
| III | Airport | **Snapping turtles** (giant) | Came up from the drainage lakes around the runways | Slow and armoured; sits under the surface and snaps at swimmers and divers who pass over it; hit the head when it pops out. |
| IV | Port | **Octopuses** | Live in the sunk containers | Arms reach over the edge and grab a thing off the deck; tickle the arm (hit it) and it drops it. |
| V | Last City seawall | All four, changed by Hollow water (they glow) | The Hollow is strongest here | Mixed groups; same tells, faster. |

Friendly animals of the coast are helpers, not hunters (pelican, manatee, dolphin): see the rescue-helper task.

## 4d. Glowjaw, the night hunter (brother A 2026-12-09: "a monster that finds you at night")
- **What it is:** a big Hollow creature, older than the mimics: a long dark eel-fish with a glowing lure on its head.
  Like every Hollow animal it eats by copying: its lure copies a **lantern**, so from far it looks like a lost boat's
  light. People who swam toward "a light in the water" never came back.
- **Evidence:** radio day 12 (Channel 6 call-in): "Don't swim to lights on the water at night. They aren't boats."
  A missing-person flyer on the pier: "Last seen swimming to a light, night of the flood." (The new opening movie
  no longer shows the lure; the flyer and radio carry it.)
- **What it does:** every night it comes to each raft and picks the one player standing **in the dark** (outside the
  fire's and torches' light). It follows that player, its lure bobbing. It cannot enter light. Close up its lure turns
  red (the tell), then it bites. Hit it (V / Hit) to send it under; it comes back later that night, a bit angrier.
- **Why it matters / what to do:** stay in the light at night, carry torches out with you, and stick together. It is
  the reason the light circle matters even when no mimics are near.

## 4e. The Deep Lights (aliens; A-AI 2026-12-10, brother A: "popular monsters most of the popular games have, like aliens")

**What they are.** Deepwell's drill went deeper than any hole before it. On March 14 it broke into a hollow under the sea
floor, and something that lived there came up the shaft with the water: small glowing people from the deep, and the
lights they travel in. Townsfolk called them "the Deep Lights" on the emergency radio before the radios went quiet.

**Evidence the player finds (dated, believable):**
- Emergency alert, March 15: "Reports of lights rising from the water near the Deepwell site. Do not approach."
- Radio caller, March 16: "It came up out of the sea, no wings, just hummed. Little blue fellas came down a beam."
- The Hollow water (the mimics, the mutants) is what leaks out around them: their lights change what they touch.

**How they play.** Some nights (from night 2) a saucer rises from the sea, glides over the crew raft and shines a cyan
beam that drops Deeplings onto the deck (small aliens; bigger Deep Warriors and Deep Brutes on later days). Then its
core turns red and it shakes (the warning), dips low over the deck for a few seconds, and you hit the red core. Beat it
and it wobbles off into the sky; the crew gets coins. At sunrise it leaves and the Deeplings slip back into the sea.

**The mothership (brother A 2026-12-10).** The big one came up the shaft first. On alien nights it sinks out of the
clouds far over the bay, a jellyfish the size of a stadium, and the saucer drops out of its glowing hatch and goes back
in when it's beaten. Radio caller, March 17: "There's a big one. It just hangs there over the water. The little
lights go in and out of it." You can't reach it yet: it is the Act V question (where do they go? what do they want?).

**The arrival cutscene (brother A 2026-12-10: "when mother ship come 3 ufo are dropped out and goes in a circle
formation around the base then first one drops").** On an alien night the whole crew sees a short cutscene (~16 s):
the mothership sinks out of the clouds ("A mothership is coming!"), three saucers drop out of its hatch ("Three
saucers fly out!"), they circle the raft in a ring ("They circle our raft!"), and the first one breaks off over the
deck and beams down the first Deepling ("First alien drops! Hit it!"). What it answers: what just happened (they found
us), why it matters (they will drop aliens on the deck), what to do (hit the alien, then the red core). Skip works as
always; when the crew skips, the first alien drops at once so they can fight sooner. The saucers then take turns:
one at a time comes over the deck (drops Deeplings, dips, gets hit) while the others keep circling; beat all three and
the mothership pulls back into the clouds. Each saucer has less health than the old single one, so the night is not
three times longer.

**Cute, then not (brother A 2026-12-10).** Deeplings look like soft mint-and-teal babies with rosy cheeks while they
wander. When one comes for you it turns purple with red eyes and a pointy grin: kids learn "purple = it's attacking".

**Why it matters / the mystery.** They are not evil: they want their home back. The Last City's wall (Act V, The
Mother) was built to keep them in the deep. What to do next each night: guard the deck, hit the light when it comes
down.

## 5. The ending (Last City)
- The gate opens. Inside it is dry, small, crowded, and real: gardens on roofs, kids, a market.
- Juno meets the crew at the radio mast: she's younger than she sounded and has been reading the same broadcast for
  years, not sure anyone was listening. "You made it. The wall was built for a few. Now it is for everyone."
- Last shot: the crew's raft tied up at the dock, the drowned world behind it, the water a little lower.
- Then the run-end screen: new relic, carry-over rewards. A new run starts at day 1 with the same intro (players
  can skip it).

## 5b. How each boss was made: the origin scenes (A-AI 2026-12-14, a/boss-origins; the boss: "cut some bosses cutscene in half and replacing with a scene of how they were made/mutated", "a literal cinematic scene")
Every boss intro now opens with a short silent film (3-5 shots, about 5-8 s, no captions, real sounds, the glowing
blue-green Hollow water in every one), then the cut-down intro and the tip. Built in `src/client/CineOrigins.luau`, shots
in `Cutscenes.luau` (`origin(...)`). Details marked *(picked)* were not in this bible before and were chosen to fit.
- **Big Sal:** dusk on the Seashell roof, the water jugs empty. Sal leans over the parapet, hauls up a bucket of the
  glowing canal water *(picked: a bucket on a rope)* and drinks it (we see it through his eyes). Night falls on him:
  he doubles over, barnacles push out of his arms, the glow throbs inside him. A flash: Big Sal stands there, the tank
  glowing on his back, his keys rattling.
- **Iggy Rex:** March 14, Rex Marlow walks down the dark Deepwell drain pipe with his flashlight past iguanas and crabs,
  turns the valve wheel; the pipe rumbles; a wall of glowing water comes down the pipe behind him. Under the water Rex,
  an iguana and a crab float together, closer and closer as the glow throbs faster. Then a moonlit night: the
  lizard-man climbs the water tower.
- **Old Toot:** a sunny morning, Tootsie the red tug pushes Deepwell's barge 7 out (TOOT). The flood: the sky goes dark,
  a wall of water rolls her under. On the glowing bottom the sunk tug lies still, then its bow lights up and moves: a face.
- **Big Yellow:** at crab level the surge brings hundreds of little hermit crabs ashore; one drinks from a glowing
  puddle. It outgrows a soda can, then a bucket, then a car door (each shot bigger). Night in the bus yard: Bus 7
  lurches up on crab legs, its headlights come on, it honks.
- **Fin:** the surge rushes up Palm Street with a young bull shark in it; he goes over the Marlowes' fence and lands in
  the pool. Days later, a hot day, the water gone: he circles alone. At night the pool glows and he grows big and bright.
- **Big Lid:** in the Lucky Gull's hold, by a swinging lantern, something knocks on the hull three times; the hull cracks
  and glowing water pours in; under the water a dark mimic *(picked: a purple-black blob with glowing eyes)* oozes into
  the pay chest, which shudders with purple light. Dusk on the half-sunk wreck: the chest grows huge among the gold.
- **Neon:** flood day under the water, crates tumble down past the mall sign that never switches off; a little moon jelly
  drifts in out of the dark, touches the sign, flashes and grows with every blink, and ends up wrapped round it.
- **Glowjaw:** deep under the bay the Deepwell pipe glows and a long dark eel-fish slides out; its cold lure turns warm
  and takes the shape of a lantern. Night: a lone swimmer *(picked)* heads for a light far off on the water; from below
  we see the dark shape waiting under the "lantern", then the light goes out (nobody is hurt on screen). Glowjaw had no
  intro before: it now plays the first night a player meets it (once per visit), ending at your raft with the
  "lantern" on the water and "Stay in the light! Hit it!".
- **Shellback:** the flooded stadium at night, the scoreboard still lit on MARCH 14. At water level a little hermit crab
  finds the glowing water and grows in throbs; the scoreboard's legs give way and it crashes into the water; the
  scoreboard rises again on the back of the giant crab.
- **Big Mardi:** storm night in the Krewe float barn; Chomper the escaped monitor lizard crawls in through the glowing
  floodwater, climbs the dragon float and slips into the paper dragon's mouth; a real lizard eye opens behind the
  painted eye; the leaking propane hisses and the dragon breathes fire, its head jerking up.
- **Scorchbill:** dusk on the airstrip's jet-fuel tank, the heron swoops and snatches an iguana sunning on top; a storm,
  fuel leaks into the glowing floodwater; lightning hits the tank with her on it; out of the fire the wyvern rises.
- **Specimen X:** night on Rig 7, a saucer's beam lifts the glowing core sample tube 14-C; in the Hatchery the aliens
  weld at the growth tank while a tiny glowing blob pulses inside; it grows into a curled baby dragon, the gauge goes
  red, a warning light flashes; its eye opens and cracks run across the glass.

## 6. Cutscenes needed (all through `CutsceneService`, defs in `src/shared/Cutscenes.luau`)
| Id | When | Who builds it |
|---|---|---|
| `Intro` | fresh run, day 1 (replaces the 4 intro panels) | B ("Story cutscenes") |
| `ActII`..`ActV` | harbor starts a new Act (camera on the raft + radio caption) | B ("Story cutscenes"), Act II first |
| `Boss1`..`Boss5` | boss intro: 3–4 shots of the landmark, the boss waking, its name as a caption | with each boss (A for Act I) |
| `BossWin1`..`5` | short: the boss sinks, the harbor lights up | with each boss |
| `Ending` | after the Mother | last |

**Your crew in the movie (A-AI 2026-12-10, brother A: "some cut scenes can include players' crew avatars too").** At
the big moments the movie shows *your* crew, as they really look, posed together on your raft: behind them looking up
at the boss when it wakes (Boss1 last shot: "THE SCOREBOARD!"), scared and pointing up when the alien drops
(AlienArrive last shot), and cheering when the boss is beaten (BossWin1 last shot). It answers "who is this about?":
you and your friends. Only the crew on that raft (up to 6), copies posed by each screen; the real players stand still
anyway (controls are off) and are hidden for that shot so nobody is seen twice.

**Underwater shots (A-AI 2026-12-10, brother A: "also underwater cutscenes, not too many, just depends on story").**
Only where the story really happens under the sea, never just for looks:
- **BossWin1 (now):** the camera dips under the surface and watches Shellback sink into the dark deep, its scoreboard
  lights going out, while the Deepwell crew badge from its shell floats up past the camera toward the light ("It sinks
  deep. A badge floats up!"). Why: it shows where the monsters go back to (down, toward Deepwell's hole) and why the
  badge matters (a clue from the drill crew).
- **Later, when those Acts are built:** the Deepwell shaft (Act V: the hollow under the sea floor, where the Deep Lights
  and the Hollow water came from) and the Last City's gate underwater (the Mother). Nothing else goes underwater.

## Landmarks (A-AI 2026-12-10, brother A: "make locations a lot more explorable")
Three tall landmarks in every crew's town, each with a climb, a view and one dated note at the top (Config `LANDMARKS`):
- **Water tower** (inland hill, NNW): "TOWN WATER LOG · MARCH 14 · 2:14 PM. The ground shook. Tank cracked. Deepwell
  trucks came for our spare pumps and drove them EAST." Clue: Deepwell took what it needed east (to the wall) on day one.
  Its binoculars spot the nearest places you haven't found.
- **Lighthouse** (rocks at the SW point): the keeper's log: Fun Day, 2:14 pm the sea shook, Deepwell's boats sailed east
  with no lights on. Clue: Deepwell left first, in secret. Its beam sweeps at night (a light to sail by).
- **Church** (NNE, SOS on the roof): "We rang this bell for 3 days. No boats came. The radio says: we are dry, sail
  east. We're going. — Pastor Ray & 12 others." Clue: the same radio you hear; others went east before you. Ring the bell.

## Easter egg: Old Gus and the cookie (A-AI 2026-12-11, brother A's idea)
- **2026-12-12 update:** what you see through the binoculars is clear now: Old Gus, side-on, sneaking BIG cookies from his open jar (reach in, chomp chomp chomp, crumbs, a happy belly rub, a 😋 bubble). He was eating your cookies all along, so the one he hands you is from that jar. His spot is always clear (never inside a palm).
Brother A: "you look at a npc through binoculars zoom in while they are doing wtv they are doing, then they look around
... then they lock on to you ... face turn mad eyes red then they run to you ... even swim ... until they get close and a
cutscene happens and he says 'hey seen you looking there (with happy face) here's a cookie' and after cutscene he
disappears back to his home".
- **Who:** Old Gus, a neighbour who never left Sunny Bay. He lives on a roof far to the EAST of the water tower (you
  have to turn the binoculars to find him), with a tarp, a crate and his secret: a big cookie jar.
- **What he's up to (brother A 2026-12-12, "doing something suspect ... to make them want to look and zoom in"):**
  from far off he looks sneaky: hands busy in an open crate, a look over each shoulder, he ducks down behind the
  crate, peeks back up, ducks again. Zoom in and it's harmless and silly: he's hiding his cookie jar. That's the
  punchline when he catches you: the cookie he hands you comes from that jar. Nothing else, ever (a kids' game). No story clue: a joke, a surprise, nothing scary in the end.
- **How it plays:** at the water tower the binoculars now give a real zoomed view (drag to look, zoom in and out).
  Keep Gus in the middle of the lens for a moment while he hammers: he stops, looks around, turns, looks straight at
  you... his eyes go red and his brows go mad, and he runs at you, swimming if he must, faster than you, until he
  reaches you. Then a short scene: his face goes back to a smile, "Hey, seen you looking there! Here's a cookie!",
  a 🍪 goes into your hand (eat it for a little food and health), and he pops back home to his hammering.
- **The lock-on and the run (brother A, round 2):** he stops hammering, his head looks left, then right, his body
  turns round, then his head snaps up onto your binoculars and holds there, red eyes... then BOOM, he runs: real run
  and swim moves, a path around walls, posts and roofs, a hop if he gets stuck.
- **Don't want the cookie? He follows you** (brother A: "if you don't take the cookie he follows you throughout the
  game trying to give you the cookie"): the scene has one big 🍪 Take button. Skip it and Old Gus keeps following you
  everywhere with "Cookie? 🍪" over his head, a few steps away, never in your way, popping up behind you if you sail
  off, until you take it (the "Take 🍪" prompt on him, only you see it). Then he grins and goes home.
- **Speed:** he runs a little faster than you walk but slower than you run (brother A: "he shouldn't get to you that
  fast"), so you see him coming and can try to run; he never gives up.
- **Never hurts you.** Once per player per game, so it stays a surprise.

## Place lookouts (B-AI 2026-12-10, tasks "Explore round 2")
After the flood, people who stayed in Sunny Bay built little wooden lookouts beside the places (four legs in the water,
a ladder, a platform, a coloured flag) to watch for boats and each other, and left one dated note up top (Config
`LOOKOUT.Notes`). Together they tell the weeks after March 14: Day 1 the fire station hears nobody; Day 2-5 people
make do (gas pumps, Splash Cove, the gator on hole 9); the pier op says Deepwell's men left before the wave; the bus
radio says "dry land east, follow the drops"; the mall roof sees the lit wall far east; Ms. Park teaches finding east
by the stars; Sal hoards the aid crates; Nurse Lee and the others follow the drops east; Rose's garden feeds a passing
raft. All ages: nobody is hurt, everyone left to go east. Reading a note marks raft attribute `Note_<Place>`.

## Holdouts (cloud Claude 2026-12-11, user: "things that would be built if the story actually happened and based on what built it will have enemies")
Besides the lookouts, the people who stayed built bigger stilt decks beside five places: legs in the water, a plank ramp,
a tarp roof, a painted sign, their crates. Everyone left east (the lookout notes), and whoever fits the builders moved in
(Config `HOLDOUTS`, HoldoutService). NOT TESTED yet; all picks are the cloud session's and the brothers change any.
| Place | Who built it | Sign | Who is there now, and why |
|---|---|---|---|
| Clinic | Nurse Lee and the staff: a dry deck to hand out bandages | FIRST AID · FREE | **Soggies**: the sick who waited there and drank the flood water |
| Splash Cove | the families from the snack bar | SNACKS UP HERE! | **Raccoons** after the snacks |
| Mall | the roof watchers who saw the wall to the east | ROOF CLUB · WE SEE EAST | **Crabs** that climbed the legs |
| School | Ms. Park's shelter, pets allowed | SHELTER · PETS OK | **Stray dogs** left when the buses came (feed one and it's yours) |
| Gator Golf | the Golf Crew, up away from the gator | GOLF CREW · NO GATORS | **Iguanas** sunning on the dry boards |
Beat or befriend who is there and the builders' stash is on the deck. All ages: Soggies turn back into people, animals run off.

## Treasure bottles (B-AI 2026-12-10, tasks row 85 extra 3)
When families sailed east, some boats were too heavy. They dropped what they could spare (a tackle box, a coin jar, a
lifeguard kit, an aid crate kept from Sal, a box Deepwell's men threw overboard) on a rope with a red float and put
a note in a bottle so the next crew could find it. By day a glowing bottle bobs near your raft: read it (Config
`TREASURE_BOTTLE.Notes`), follow the red ❌ buoy and dive 14 studs for the chest. All ages: gifts from people who
made it out, nobody is hurt; the notes point east like the lookouts do.

## Far places (A-AI 2026-12-11, brother A: "bigger map of water")
Three places out past the town, one on each open side, each one a piece of evidence you can stand on:
- **Deepwell Rig 7** (south, out in the Gulf): the rig from the opening movie. The control room board: "RIG 7 · MARCH 14 · 2:14 PM · DRILL HIT WATER AT 31,000 FT · ALL CREW TO BOATS · SAIL EAST · DO NOT RADIO THE TOWN". What it answers: the crew knew first and left without warning anyone. Break into the crew quarters and the control room.
- **Sunny Bay Causeway** (east, the road to the mainland): the highway bridge, broken in the middle. A sign: "BRIDGE CLOSED · MARCH 14 · DEEPWELL TRUCKS ONLY"; a Deepwell truck loaded with the town's water pumps slid down the fallen span (the water tower note: "Deepwell trucks came for our spare pumps and drove them EAST"). Break into the toll booth and the truck.
- **Batiste Shrimp Docks** (west, along the coast): Captain Lou's old docks. His chalkboard: "GONE SHRIMPIN' · MARCH 14 · BACK BY DARK - LOU": why he was on the water and floated. Two shrimp boats in the slips, one half sunk. Break into the fish market and the ice house.

## Crews that meet at sea (A-AI 2026-12-12, brother A: "keeping story the same ... making them apart of story if you become a crew")

The story stays the same for everyone. A solo sailor can crew up with someone they meet before day 100 (both say yes).
From the next story scene on they are a crew in it: the cutscene sets pose every crewmate on the raft, the Act radio's
"what now" line is said to a crew ("Downtown next, crew. Stick together!"), and the ship's log notes who joined. The
joiner sails at the crew's day from then on (SaveService syncs a crewmate to its leader's day).
## Things the sea does (A-AI 2026-12-11, brother A: "way more events"; built in `RandomEventService` + `SeaEventsService`)
A drowned Gulf town does not sit still. Each of these is something that really happens after a flood on this coast, so
a kid learns the sea by living through it. Something small comes every 2-3 days, something big about every 10; the
ship's log writes each one down, so the log reads like a real survivor's diary.
- **Low tide morning** (what happened: the Gulf has tides; on a low one the water drops a few feet). Car roofs, a house
  roof and a bus stop come up out of the water round the raft with the old waterline stain on them, and a sack of
  floated things is caught on each. *Why it matters:* the town is still down there. *Do:* swim over and grab the sacks
  before the tide comes back and they sink again.
- **Cold snap** (real: Florida gets freak cold mornings, and cold iguanas go stiff and drop out of trees; the weather
  service really warns about "falling iguanas"). The light turns blue, everyone's breath puffs, and iguanas go stiff
  (❄️ over them). An iced-over bit of roof drifts close with two on it. *Do:* bonk the stiff ones off their roofs for
  coins while they can't hiss or chase.
- **Drifting house** (big; after floods whole houses float off their slabs). A beach cottage drifts in and snags beside
  the raft, porch facing you, with a ramp and a ladder. *Do:* climb in and search the fridge, the toy box and the
  dresser. Then it groans, bubbles and sinks. *Why it matters:* someone lived here; the house got loose, the people
  got out (nobody inside).
- **Radio call.** The raft radio crackles: a survivor stranded on a float far out (one of the town's helpers this sea
  doesn't have yet) is calling for help. A 📻 cue points the way. *Do:* go and free them (beat the guards or cut the
  net, as with every helper); they join the raft and go on the MISSING board.
- **Jelly bloom** (at dusk; warm still water after a flood brings jellyfish blooms). Glowing pink and blue jellies drift
  round the raft. *Do:* don't swim into them (they sting a little); hook or net them from the raft for coins.
- **Gulls circling.** Gulls circle and call over one spot: fishermen know that means something is under the water.
  *Do:* swim there and open the crate glowing under the surface; the whole crew gets what is in it.
- **Oil on the water** (the town's gas station tanks and the Deepwell barges leak). A dark slick with a rainbow sheen
  drifts toward the raft; boats go slow in it. *Do:* row around it, or light its red buoy with a torch while it is
  still far away: a huge safe fireball burns it off and the crew gets coins. Light it too close and the flash scorches
  the raft.
The old three stay: **Fog** (mimics come out of it), **Storm** (waves crack the raft), **Tanker** (big; crates float off).
Seven more (A-AI 2026-12-12, `SeaEventsMoreService` + `SeaEventsMore.client`):
- **Drop gone wrong.** The relief planes still drop crates, but the Gulf wind is strong: this one's chute caught a
  gust and it came down far off, on a roof or a half-sunk bus stop. A 📦 cue points there. *Do:* get there before it
  sinks. *Why it matters:* someone out there still flies relief drops (the Last City has planes).
- **Toll boat.** Two raiders (Soggies) took the old causeway toll booth, bolted it on a barge and now "charge a toll"
  to pass. A gate arm with a bucket, a lamp sweeping the water, their junk net behind. *Do (pick one):* drop a little
  plastic in the bucket (they wave you by and cut their junk net loose for the crew), beat them both (their cash box),
  or swim round behind and grab their sacks while the lamp looks away (stand in the light and they throw bottles; a
  red ring shows where first).
- **Light flyover** (big, at dusk). A Deep Lights saucer crosses the sky, slows over the raft and sweeps a beam over
  the deck. *Do:* hide under a roof (or dive): anyone caught floats up in the beam and drops (no harm). Hidden the
  whole time = coins, and it drops glowing deep glass round the raft as it leaves. *Why it matters:* the Deep Lights
  are looking for something, and they look at people (Act V).
- **Waterspout** (big; the Gulf gets real waterspouts in summer storms). A twisting spout crosses the water past the
  raft. *Do:* stay out of it (swimmers and boats too close are thrown); it flings floating junk round the raft to grab.
- **The power is back** (night). For a minute, a town's lights flicker on far to the east, with a tall light over it,
  and the raft radio crackles. The log: "Lights came on far to the east, where the Last City is. Someone has power!"
  *Why it matters:* the first proof with your own eyes that the Last City is real and still has power. *Do:* nothing to
  fight; the 💡 cue shows which way to sail.
- **Lou is stuck.** Captain Lou (the swap-boat man) went salvaging a floating billboard and flipped his skiff. He
  waves from the billboard (his swap boat stands empty meanwhile). *Do:* swim over and help him; he gives the helper
  coins and a torch, the whole crew a few coins, then goes back to his shop. *Why:* he is the one grown-up who stayed
  afloat on his own; now the kids help him back.
- **Parade float** (big). The Shrimp Fest flamingo float broke loose from its shed and drifts by, its old speaker still
  playing, confetti blowing, balloons tied on. *Do:* pop the balloons for loot before it drifts on. *Why:* the town
  had a festival the week of the flood; the float was built for it.
## The raider nests (A-AI 2026-12-11, brother A: "everything you missed like this relay", "nothing is locked", places that appear because something happened)
**What happened.** The raiders are mimics too (§0): Hollow animals that live by copying. The ones that hunt the town at
night watched people row boats and grab loose things, so now they do it: they row stolen dinghies, take what lies
loose on your raft and carry it home, like a pack rat to its hole. Home is a **nest**: a fishing boat that half sank
off the beach, with plank decks they lashed to it, their boats tied all round, a drum fire (they love heat and light)
and a red flag with their own toothy grin on it, copied from the mimic mouth.
**Evidence you see.** The smoke column on the horizon the morning after a raid, your own crate or barrel in their
heap, the raider boats from last night tied to it. The Ship's log writes it down ("Raider smoke out at sea: their nest.
Our stuff is there.").
**Why it matters / what to do.** It is your stuff. Follow the smoke (and the 🏴‍☠️ pin on the map), beat the guards,
open their chest: you get back what they took plus their stash. Beaten, the nest sinks. Each nest you beat makes them
bring more and tougher guards next time. Skip it and it waits there until the next raid, then they move to a new one.
**The warning.** Raiders set out at dusk on their raid nights and blow a stolen ship's horn as they leave the nest.
So the evening before a raider night you hear a far horn and see their lantern lights on the horizon, on the side
they will come from (the side their nest is on).
**The big nests (every third).** The decks form a ring round open water with a ring of buoys: the raiders keep that
middle free for something big they serve, the thing their loot is for. (**Old Toot**, the tugboat mimic boss, sleeps
there: see below.)
All ages: the guards are the same crate mimics as always and sink away when beaten; no people are hurt.

### Old Toot, the raiders' tugboat (big raider nests, every 3rd nest; A-AI 2026-12-13, built: OldTootService)
- **What happened (the true story):** Old Toot was *Tootsie*, Sunny Bay Harbor's old red tug No. 2, the one every kid
  waved at from the pier. On the morning of March 14 Deepwell paid triple to have barge 7 pushed out to Rig 7 "no
  questions" (his captain wrote it in the tug's log). The water came up that afternoon; Tootsie sank at the harbor
  mouth and sat in the Hollow water on the bottom. He woke up a mimic: a tug with a face, his bow a mouth with the tyre
  bumpers for lips, his smokestack still puffing. The crate raiders found him and treat him like their grandpa: they
  bring the shiny loot to the middle of the nest, and that is where he sleeps.
- **Evidence:** the big nests' empty middle with its ring of buoys (kept free for him), bubbles in the middle, a dark
  tug-shaped shadow under the water. After the fight his logbook page goes in the Ship's Log.
- **Wakes:** beat the nest's guards and walk up to the buoy ring: bubbles, then he pops up with a splash ("OLD TOOT!").
  The chest stays locked while he is up.
- **The fight (kid-safe, every attack shows its tell first):**
  1. **Honk:** he glides close to you, puffs up (thick smoke), a red lane runs from his bow toward you, then TOOOOT:
     the horn blast hops everyone in the lane back. Step out of the lane.
  2. **Tyre Toss:** red circles on you; he flings his tyre bumpers onto them. Move off the circle.
  3. **Ram:** he backs up, a red lane crosses the ring toward your deck, the engine revs, then he charges and bonks the
     deck edge. Step aside.
  4. **Wake Ring** (from two-thirds health): he spins round once; a big red circle round him fills, then a wave
     splashes over the inner decks. Step back to the deck's far edge.
  - **The weak spot:** after a Honk or a Ram he is out of puff and his **smokestack top glows**: hit it (close by, or
    with a shooter). Three hits in a row make him reel and it stays open longer. Hitting the hull does nothing.
  - **Angry at one-third:** sparks fly from his stack, he comes faster and throws three tyres at once.
- **Beaten:** a sad little "toot... toot.", a slow spin, nose up, and he sinks away backwards for a nap on the bottom
  (silly, not hurt). Loot pops out to each fighter (coins, scrap, rope, a medkit), the chest unlocks, Ship's Log: "Old
  Toot sank away. His log: DEEPWELL PAID TRIPLE · PUSH BARGE 7 TO THE RIG · MARCH 14." (the same Deepwell trail).
  The next big nest has him again.
- **Personality and voice:** a sleepy, proud old harbor grandpa, a bit deaf; toots instead of shouting ("Who woke Old
  Toot?", "Full steam!", "Ow! My stack!", "Time for a nap...").
- **Look:** the Blender tug (red and white hull, tyre bumpers, cabin with eyes, black stack); a later creature builder
  remakes it with clips per move (Config OLD_TOOT.Clips).

## Fallen Light: the saucer crash sites (A-AI 2026-12-11, brother A: "everything you missed like this relay"; Config.AFTERMATH.Crash)
**What happened.** The Deep Lights' saucers are not made for a fight. When a crew beats all three saucers of one night,
the mothership has nothing left to call home: the last saucer's light goes red, it tumbles, and it falls burning into
the bay (everyone on the raft sees the fire streak and hears the boom). By morning its wreck is out there: a scorched
crater, the cracked hull dug in, the glass dome thrown off, blue fire still flickering, and bits of its glowing hull
scattered round (they are good scrap: walk into them).
**Evidence you find (one clue per wreck, in this order).**
1. *On a sandbar:* a yellow Deepwell sample case in the wreck. "CORE SAMPLE 14-C · 9,800 FT DOWN · MARCH 13 · KEEP COLD".
   What it means: the drill brought up a piece of their home the day before the quake; they came to take it back.
2. *Through a drowned house roof:* a coast guard handheld radio, still on. Last call, March 17: "The lights fly home at
   dawn. All of them, the same way. South, to the rig."
3. *On a car park roof:* the saucer's own map screen, broken off and still glowing: the bay, and every light's path
   drawn to one spot, Deepwell Rig 7. A blue beam from the wreck points out to sea that way, and a 👽 pin marks the rig
   on the map. The mothership lives under the rig, in the shaft Deepwell drilled (the Act V question: what is down there).
**Why it matters / what to do.** Winning an alien night now leaves a reward and a step of the mystery: follow the
smoke (☄️ pin), take the glowing bits, read the clue. Each wreck lies somewhere else and looks different. A newer crash
replaces an old wreck nobody visited.

## What the bosses left behind (A-AI 2026-12-11; Config.AFTERMATH.Aid / .Stadium)
**Big Sal's aid room.** Sal kept the last aid crates locked in the storage shed on the garage roof next door: a roll-up door,
a chain, a padlock. Beat him and he lets go of the keys: the door rolls up, the light comes on, and inside are three
orange aid crates (food cans and water, a medkit and rope, scrap, plastic and coins) and Sal's own map on the wall.
The map has a red X by the Causeway, "LAST CRATES FELL HERE · APRIL 2", and an arrow east, "PLANES WENT TO THE WALL".
Out by the Causeway, one last aid crate still floats on its pallet under its parachute (📦 pin). What it means: the
planes flew on east to Deepwell's wall; Sal's people got the leftovers. Next: follow the planes.
**The stadium team room.** Shellback took the stadium's scoreboard as its shell, so the real stadium in town (north-
east, the tallest thing on that side) stands there with an EMPTY scoreboard frame and a chained grille over its main
gate. Beat Shellback and the grille rolls up and the floodlights come on: the crew can walk into the dry team room
behind the gate. Inside: the concession cooler (water and food), the first-aid kit (medkits, torches) and the team's
gear locker (coins and scrap), and the storm-shelter log on the wall: "MARCH 15: 212 of us in the stands. MARCH 20:
Deepwell boats took 40 east, 'workers only'. MARCH 22: the crab came up through the field. Everyone out." What it
means: the stadium was the town's shelter until Deepwell picked who could leave, and the crab came after. A new run
locks both rooms again and refills them.
## Air vents (A-AI 2026-12-11, better swimming)
**What happened:** when the sea came up on March 14, the town's water mains and gas lines were still full of air and
pressure. Where a pipe burst on the sea floor, the trapped air (and the air pumped by the buried pump stations, still
running on the solar backup) keeps leaking out as a column of bubbles. Old Gus's radio tip: "Lost your breath? Find
the bubbles. The town's pipes are still breathing."
**Why it matters:** you can stay down longer near one: swim into the bubbles and your air fills back up. That makes a
long underwater fight fair, and gives every dive a safe spot to come back to.
**What to do:** look for the rusty pipe with the glowing cyan ring and the bubble stream; swim into it when your
bubble ring turns red.

## Neon, the jelly on the mall sign (A-AI 2026-12-11, brother A: "there should be also underwater bosses", "a bit more bosses")
The Downtown biome boss from §4b, moved under the water (tasks.md "Dive" step 3). Open from day 1; no jobs first.
**What happened:** the tall "SUNNY BAY MALL" pylon sign stood in the front car park. Deepwell paid for it ("proud
sponsor") and wired it to the mall's roof solar panels with a power box that says DEEPWELL SPONSOR · NEVER SWITCH OFF,
so it never went dark: when the car park flooded on March 14 the sign kept blinking under the water, night and day.
A moon jelly from the bay drifted to it. Like everything that lives in the Hollow water, it grew where the glow was
strongest, and it ate the light: now it is as big as a bus, wrapped round the sign, and it pulses on every blink.
**Evidence (dated, believable):** mall security guard's last log, March 22: "Car park sign still on under the water.
Something big and see-through sits on it. It blinks WITH the sign." Juno on the radio: "It blinks like the big light
over the bay. Like it's calling home." (the mothership, §4e: the Deep Lights' glow is what makes jellies grow; why it
"calls home" is the Act V question).
**Why it matters:** it is the first boss you fight under the water, with the new swimming: dodge by swimming up, down
and sideways, kick through a zap, find air at the burst pipe by the sign. And its glow points the same way as the Deep
Lights: the lights and the Hollow water are one story.
**What to do (the fight):** swim close to the sign under the mall and it wakes (short intro: the sign, the jelly, the
switch). Its arms glow yellow before a zap (get out of the yellow line, or kick through it); a ring spreads out flat at
your height (swim up or down over it); it sucks the water in (swim away); it drops baby jellies that sting a little
(one hit pops one). Pull the big switch on the sign's power box: the sign blasts full light, the jelly is dazzled, curls
up and its top glows pink: hit it! At two-thirds and one-third health it gets angrier (faster, more babies). The broken
water main by the sign bubbles air, so nobody drowns in the fight. Beaten, it lets go of the sign and swims out to sea,
calm and cyan again, toward the big light over the bay. The crew gets Plastic, Scrap and Rope, the Neon Lamp trophy
(a little jelly in a jar) and a Ship's Log line with the power box's words.
**Its voice:** a jelly can't talk; the mall's old speaker on the sign crackles shop announcements in time with its
glow ("Attention shoppers! The mall is... OPEN!", "Flash sale!", "Cleanup on aisle three!").
## A wider bay (a/map-wide, 2026-12-11, brother A: "increase the size of a map ... without everything being so cluttered")
- **What happened:** after the 2:14 pm shake the ground under Sunny Bay sank a few feet (when Rig 7's drill hit the water
  31,000 ft down, the rock under the coast settled, the way real coasts sink over oil and gas fields). The low streets between the buildings went under first, so
  from the deck you only see the tall things, with wide open water between them. The bay looks twice as big as the town
  map on the gas station wall, because everything low is gone.
- **Why it matters:** every place is now a real trip. The near ones (gas station, Splash Cove, Gator Golf) are a long
  swim; the middle ones need the boat; the far ones (rig, causeway, shrimp docks) are open-water trips where gators and
  mutants live. The landmarks (water tower, lighthouse, church) stand in the gaps, so you always have a tall thing to
  steer by, and palm islets, floating junk and loose loot fill the water between.
- **What to do:** look for the tall shapes (they stay on the skyline), pick one, sail to it. The map (M) shows the whole
  bay. Out past the far places is a ring of open sea where new places can go later.

## The outer ring (A-AI 2026-12-11, a/map-wide; brother A: "adding also more main locations too without everything being so cluttered")
Four places out at the edge of the bay, past the far places. Each is something a Gulf beach town really has, in the spot it
would be, and each holds one piece of evidence you trigger yourself (no reading needed: you see it happen).
- **Starlite Drive-In** (north, on Coastal Highway at the edge of town). The marquee: "FREE MOVIE · MARCH 14": Deepwell paid
  for a free movie night after the Fun Day. Press ▶ on the projector in the snack bar and the big screen shows the last
  thing it showed: the movie title card, then the emergency alert "MARCH 14 · 2:20 PM · FLOOD! GO UP HIGH", then a
  Deepwell ad "DEEPWELL HOMES · LIFE BEHIND THE WALL". *What it answers:* the alert came only six minutes after the
  2:14 shake, and Deepwell was already selling homes behind a wall.
- **WAVE 98.1** (north-north-east, the radio station on the hill, where stations put their masts). The power is off.
  Turn on the backup generator: the mast's red lights blink again (a light to steer by at night) and the DJ's last tape
  plays: "WAVE 98.1. March 14, 2:30 pm." / "Deepwell says: don't say flood." / "I'm saying it. FLOOD. Go up high!"
  *What it answers:* Deepwell tried to keep the town quiet (same as Rig 7's "DO NOT RADIO THE TOWN"); one DJ didn't.
  Climb the mast for the view and a lockbox.
- **Pelican Point Coast Guard** (south-east, the station on the Gulf point). The duty board: "MARCH 14 · RIG 7 MAYDAY ·
  ALL BOATS → RIG 7". Its lifeboat still hangs on the davit, never launched. Pull the lever: the lifeboat comes down
  and its emergency kit (a Gold Safe) is unloaded on the dock. *What it answers:* why no rescue boats came: every boat
  was sent to save Deepwell's rig crew, and the rig had told nobody about the town.
- **Sunny Bay Airstrip** (west, on the flat land along the coast). Benny's yellow banner seaplane still floats at the
  dock. Spin the propeller: the engine roars and the banner it was to fly rises out of the water: "DEEPWELL FUN DAY ·
  MARCH 14". The flight board: "MARCH 14 · AID FLIGHTS → DEEPWELL SITE B" (the same Site B as Big Sal's aid list).
  *What it answers:* the aid planes were real, they just flew to Deepwell's wall instead of the town.
- **Why it matters / what to do:** they are the furthest trips in the bay (open water, gators, mutants on the way), each
  with chests, a climb or a dock with room to walk round, and a tall light you see from home. Each one found counts on
  the places goal and goes in the Ship's Log.

## The fire bosses (A-AI 2026-12-12, realism-6; the brother's AI: "start the new bosses", Big Mardi and Scorchbill)
Two "glued" bosses, like the mimics: two animals the Hollow water joined in one body, plus the thing they hid in. Both
breathe fire, and the fire is real fuel from the town (a parade float's propane, the airstrip's jet fuel), so you can see
where it comes from and switch it off. Both follow "Nothing is locked. Some things have not happened yet."

### Big Mardi, the parade-float dragon (Krewe Float Barn, west side)
**What happened:** Sunny Bay's Mardi Gras club, the Krewe of Pelicans, kept its floats in a big tin barn on the west
side, past the shrimp docks. Their pride was "Big Mardi", a 40-foot green-and-gold dragon float with a smoke machine in
its mouth and a propane tank behind the head for the "fire poof" at the end of the parade. Two weeks before the flood a
pet Nile monitor lizard ("Chomper", six feet long) got out of a house on Bayou Road and was last seen near the barn.
When the water came up on March 14 it climbed into the dry float to hide. The Hollow water did to it what it did to Big
Sal and the mimics: it grew, and it grew INTO the float. The papier-mache dragon head is now its head, the float's wheels
are under its belly, the gold scales are stuck in its real scales. Monitor lizards hunt by heat: it learned that a hiss
over the smoke machine and the leaking tank makes fire.
**Evidence (dated, believable):** a flyer on the barn door, March 13: "KREWE OF PELICANS · FLOAT BARN LOCKED TILL
PARADE DAY · DON'T LEAVE THE PROPANE ON BIG MARDI, IT LEAKS! - Captain Lou". A Fish and Wildlife notice, Feb 28:
"ESCAPED NILE MONITOR · 'CHOMPER' · 6 FT · DO NOT APPROACH · last seen near Krewe barn". The float's sponsor plate:
"DEEPWELL · PROUD SPONSOR OF THE KREWE OF PELICANS".
**Why it appears now:** cold-blooded lizards come out for warmth. The first time the crew builds the raft fire bigger
(fire level 2), the smoke drifts west over the barn and Big Mardi wakes up. From then on the barn is on the map. Juno on
the radio: "Something big just smashed the doors of the old float barn. It's following your smoke!"
**What to do (the fight):** walk into the barn and it wakes (short intro: the barn doors, the float dragon, the real
lizard eye blinking inside the paper head, the gas tank hissing). Its moves, each with a red warning first:
Flame Breath (a cone in front, then it sweeps), Tail Whip (a ring round its back half: jump or step out), Float Charge
(it rolls forward on the float wheels along a strip) and, angrier, Bead Toss (Mardi Gras beads land on circles). After
every breath it pants with its mouth open and the paper head tips up: its real lizard head (the weak spot) glows: hit
it! The big red GAS valve on the barn wall shuts the propane off: it chokes on its own smoke, flops down and its head
stays open much longer. At two-thirds and one-third it gets faster; in the last phase the leaking tank drips burning
puddles that stay on the floor for a while (walk round them). Beaten, it crawls out of the barn and slides into the bay,
calm, the paper head left behind. The crew gets Scrap, Rope and Coins, the "Krewe Crown" trophy and a Ship's Log line
with the sponsor plate.
**Its voice:** a lizard can't talk; the float's parade speaker crackles the Krewe's parade calls in time with its moves
("Throw me something, mister!", "Happy Mardi Gras!", "Make way for Big Mardi!").

### Scorchbill, the heron-iguana wyvern (Sunny Bay Airstrip fuel tank)
**What happened:** a great blue heron nested every spring on top of the airstrip's round jet-fuel tank, and the iguanas
that sunned on the warm tank were its favourite food. When the flood came the tank leaked jet fuel into the water round
the airstrip, and the Hollow water joined the heron and an iguana it was carrying: a wyvern with a long heron neck, a
heron's dagger beak grown with little teeth, an iguana's scaly body and spines, and wings with iguana claws on the bend.
It drinks the fuel that seeps out of the tank and spits it burning.
**Evidence:** the tank's stencil "JET A · DEEPWELL CHARTER · SITE B RUN" (the same Site B the aid flights went to, on the
flight board); the tower log, March 14, 16:02: "Bird strike on the fuel tank again. That heron. Lightning cell west.";
a birdwatcher's note pinned in the hangar: "Great blue nesting on the fuel tank AGAIN. Third year. Calling her Scorch."
**Why it appears now:** on a storm night lightning hits the airstrip tower; the beacon blows out in sparks and the spark
lights the fuel on the tank. Scorchbill wakes in the fire. From then on she nests on the tank.
**What to do (the fight):** walk onto the fuel pad and she wakes (intro: the storm, the bolt on the tower, the tank
catching, the wyvern unfolding). Her moves: Dive (she climbs, circles and dives along a red strip: dodge sideways),
Fuel Spit (burning blobs land on circles), Wing Gust (a ring that pushes everyone back). The RUNWAY LIGHTS switch box on
the pad: pull it while she is up in the air and every runway light flashes at full power. She is dazzled, crashes down
on the concrete and the soft chest under her wings glows: hit it! At two-thirds she dives faster. In the last phase
(one-third) the fuel tank catches fire: burning patches spread on the pad and stay; her dives leave a line of fire.
Beaten, she flaps away over the sea, smoking, back to being a big grey bird with an iguana's tail. The crew gets Scrap,
Rope, Coins and a Medkit, the "Scorch Feather" trophy and a Ship's Log line with the tank stencil.
**Its voice:** the airstrip tower radio, stuck on, crackles controller calls ("Sunny Bay tower, traffic inbound!",
"Runway one-four, cleared to land!", "Mayday, mayday!").

## Specimen X, the Hatchery dragon (A-AI 2026-12-13, realism-6; the boss: "the dragon one too")
**What happened:** the Deep Lights came for core sample 14-C (the tag in the first saucer wreck: "9,800 FT DOWN · KEEP
COLD"). It is not rock. It is a living cell line from under Deepwell Rig 7, the same thing that makes the Hollow water.
The aliens took what was left of the sample to the sandbar past the Lucky Gull wreck and built a field lab there, the
Hatchery: a cracked glass growth tank on legs, cold pipes, a parked saucer and scaffolding. Every saucer the crew beats
is one less hauler bringing the coolant the tank needs. After three, the tank is running warm, and what grows in it is
waking up too early: a four-legged dragon with leathery wings, pale grey-violet lab skin, glowing teal veins and stitched
scars, with a steel collar and a tag reading "SPECIMEN X".
**Evidence:** the tank's plate "SPECIMEN X · LINE 14-C · KEEP BELOW 4 °C"; the coolant gauge in the red; a crate of
Deepwell sample tubes with the same March 13 date; on the scaffold a torn page in Deepwell's style, "Growth rate
unstable above 4 °C. Do not wake." (the aliens copied our labels).
**Why it appears now:** after the crew's third saucer win (AlienService counts the raft's wins) the Hatchery shows up on
the sandbar, and the aliens are still working on the tank.
**What to do (the fight, three ways):** land on the sandbar and the intro plays: two aliens welding at the tank, the
dragon twitching inside, a warning light, the glass cracking, it bursts out and roars at everyone. It attacks the crew
AND the aliens: its breath, tail, charge and dives hurt any alien caught in them too. The aliens keep shooting at the
crew (red circle, then a zap) and more drop from the saucer. Its moves: Plasma Breath (a teal cone of fire), Tail
Sweep (a ring), Charge (a strip), Goo Spit (circles of hot gel) and, from two-thirds, a Dive with its wings. The weak
spot is its glowing throat sac: it opens after a breath (it pants). The big trick: the blue COOLANT valve on the tank
sprays freezing coolant over it (it was grown cold), it locks up, frost on its skin, and the throat sac glows: hit it!
In the last phase hot gel puddles stay on the sand. Beaten, it slumps into the shallow water and the aliens flee in the
saucer. The crew gets Scrap, Rope, Coins and a Medkit, the "Specimen Tag" trophy and a Ship's Log line with the plate.
**Its voice:** the lab's speaker, an alien voice reading Deepwell's own warnings back in a flat robot voice
("Specimen awake. Specimen awake.", "Temperature critical.", "Containment... failed.").
## People on the way: goal talk, talkers, traders, warners (A-AI 2026-12-12; boss "Yes, build it"; lines: docs/voice-lines-goal.md)
Everyone at sea has heard something about the Last City. The people you meet learn your goal (Mom, the last boats on
day 100) in different ways (you tell them, they hear Mom on your radio, they already know) and react like real people:
hope, doubt, wanting to come along.
- **Rescued helpers** (Hank, Rosa, Coach Dale, Nurse June, Grandpa Joe, Mo): one short exchange at the rescue, picked at
  random: told / find out / already know / doubt. With a crew, the player line comes from whoever freed them.
- **Drifters**: call to you as you near their raft; one doubts there are boats at all; after you help or trade, one
  gives you something "for your mama".
- **Radio**: Captain Lou at days 25, 50, 75; Juno once ("I said yes"); Mom at days 30, 70, 90, 99, more worried each
  time. Day 100: a short dock scene where you reach Mom ("There you are"), Lou behind.
- **Talkers** stand where people really shelter and each believes something different, all hints, none the answer:
  Sister Grace on the Seabreeze Hotel roof (end times, but "we look after each other"); Ray the rig welder on the Fire
  Station roof ("That oil rig did this": Deepwell); Uncle Dwayne on a Palm Street roof ("Why else build a wall a year
  early?": the wall); Tasha on Sunny Bay Pier looking for her two boys (the cost); Old Earl in his skiff by the Clinic
  ("Never seen water that glows": the Hollow).
- **Traders** take one of our own items for a true tip, marked on the map: Pearl on her houseboat by the Mall (a fish
  for an untouched loot stash or the place that has what you need); Marcus the lifeguard on his tower (a water bottle
  for what's coming tonight or where a boss's weak spot is).
- **Warners** speak as you pass and are hooked to the real schedule, so they come true: Deb with her hand radio (storm
  night tonight, or a quiet night), Tony the dock worker (raider boats with lights out), Lil Kev on the Bus Yard office
  roof (stay away from the bus yard after dark: Big Yellow).
