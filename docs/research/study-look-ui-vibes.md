# Study: look, UI and "vibes" next to the hits (A-AI helper, 2026-12-09)

Brother A: our game looks "too cartoony pop", the UI is "plain with emoji/logo", and it should sit next to the hits in a
side-by-side screenshot. He also said 100 Days at Sea reminds people of One Piece, so we should find popular things
like that and add them to ours. This file is in our own words. Sources are at the end. "(?)" marks things that are
unsure: from memory or from a single screenshot, not from a written source.

---

## 1. LOOK side by side

| Game | Light / sky / fog | Water | Colour and contrast | Materials | Day vs night |
|---|---|---|---|---|---|
| **99 Nights in the Forest** (our hands-on 12-09) | Soft grey fog hides the map edge; fog = gameplay (fire level lifts it). Shadows on (ShadowMap or Future, ?) | Ponds glow bright blue at night | Very saturated lime grass, but few colours, and the grey fog calms it | Chunky low-poly parts, mostly flat colour, dark-green trees | Night is deep **purple-indigo, not black**. Ground in the fire radius stays fully saturated, so the camp is cosy and the danger is "out there" |
| **Fisch** (hands-on 12-08 + reviews) | Strong atmosphere and weather (fog, rain, aurora); lighting changes through the day and "looks good for Roblox" | Terrain water with reflections; each zone tints differently | Reviewers say both "colorful, clean" and "muted, realistic-leaning" (they disagree). In-game it is mid saturation with real shadows: **realistic light on simple shapes** | Low-poly "cozy" models, but with Roblox's real materials (wood, rock, grass) instead of plastic | Dark nights with lantern pools; stars; events change the sky colour (?) |
| **100 Days at Sea** (hands-on 12-08) | Bright clear sky, a light horizon haze | **Bright saturated ocean blue**, terrain waves (brother A likes this water) | High saturation, but the UI is "paper" (polaroids, corkboard) and that grounds it | Mixed: stylized raft and islands | Nights darker, with fire on the raft |
| **Dead Rails** (game tags + videos, ?) | Thick warm dust haze over a desert; long draw distance along the track | (none) | Warm sepia/orange, low-mid saturation, high contrast | Realistic-ish materials (sand, wood, metal) | Very dark nights where the train lights matter; a "blood moon" style night (?) |
| **Grow a Garden** (videos, ?) | Flat bright light, soft shadows | (none) | **The "cartoony pop" end**: very high saturation and brightness, little contrast | Flat colours, smooth plastic | Mostly day. Event weathers change tint |
| **Forsaken** (guides, ?) | Dark, foggy horror lighting | (none) | Low saturation, high contrast | Mixed realistic | Always dim |

**What separates "stylized-realistic" (Fisch, 99 Nights, Dead Rails) from "cartoony pop" (Grow a Garden, us now):**
1. **Low Ambient**, so shadows have depth. High Ambient fills every shadow with grey-blue and everything looks
   like a flat toy. Ours is very high now: day `Ambient 160,172,186`, `Outdoor 138,152,172`.
2. **Real materials, not SmoothPlastic.** Wood grain, sand, concrete and metal catch the light. Shapes can stay
   simple ("low-poly cozy" = Fisch). MaterialVariants (painted wood, wet concrete, barnacles) do the rest.
3. **Atmosphere with depth**: haze at the horizon so far things fade blue. Fog is part of the mood.
4. **Saturation comes from a few chosen things** (water, loot, lanterns, signs), not from a +0.28 global boost.
   Ours: `Sat 0.28` + `Bloom 0.8 / Threshold 1.2` = everything glows and pops.
5. **Water with reflections** (`WaterReflectance` high) and a deeper colour. The sun glint does the sparkle.
6. **Env lighting on**: `EnvironmentDiffuseScale` and `EnvironmentSpecularScale` = 1, so the sky lights the
   shadows and wet/metal things shine (this is the "PBR look").
7. Character scale stays Roblox default (players are about 5 studs). Props are built to player scale, with a few
   giant landmarks (all the hits do this).

### Settings for us: "stylized-realistic, not cartoony pop" (starting values; tune by eye in a test place)
Set once (Lighting):
- `Technology = Future` (Roblox falls back automatically on low-end phones), `GlobalShadows = true`, `ShadowSoftness = 0.15`.
- `EnvironmentDiffuseScale = 1`, `EnvironmentSpecularScale = 1`.
- **Sky**: a real cloud skybox (soft painted cumulus), plus `Terrain.Clouds` (`Cover 0.5`, `Density 0.55`, white).
  `Sky.StarCount = 3000`, `MoonAngularSize = 14` (a big friendly moon).
- **Bloom**: `Intensity 0.35, Size 24, Threshold 1.8` (only the sun glints, neon and lanterns bloom). **SunRays**: `0.04 / 0.8`.
- **Far blur**: keep ours (`FarIntensity 0.25`). It works like Fisch's haze.
- **Terrain water**: `WaterColor 14,86,140` (deep ocean blue, a bit darker than now), `WaterTransparency 0.35`
  (0.55 now, so the bottom shows through like a pool), `WaterReflectance 0.9`, `WaterWaveSize 0.2`,
  `WaterWaveSpeed 4–6` (brother A wanted calm; ours is 3).
- **Materials**: raft = `WoodPlanks` + a painted-wood MaterialVariant. Ruins = `Concrete`/`Brick`/`Slate` with faded
  paint colours (keep art-style rule 1). Metal = `DiamondPlate`/`Metal`. Sand = terrain `Sand`.
  No `SmoothPlastic` on anything big.

Per time of day (these map onto our `LOOK_KEYS` fields in Config):

| Field | Day (8–16) | Dusk (17.5) | Night (19.6–5.4) |
|---|---|---|---|
| Brightness (`Bright`) | 3 | 2.2 | 1.0 |
| ExposureCompensation | -0.1 | 0.1 | 0.3 |
| Ambient | 70,78,92 | 90,62,70 | 34,32,70 |
| OutdoorAmbient (`Outdoor`) | 128,136,150 | 160,110,100 | 70,66,130 |
| ColorShift_Top (`Shift`) | 255,236,200 | 255,160,110 | 140,130,230 |
| CC Saturation (`Sat`) | 0.08 | 0.15 | -0.05 |
| CC Contrast | 0.15 | 0.12 | 0.12 |
| CC TintColor | 255,248,236 | 255,226,206 | 205,212,255 |
| Atmosphere Density | 0.32 | 0.36 | 0.38 |
| Atmosphere Offset | 0.25 | 0.2 | 0.15 |
| Atmosphere Color (`Air`) | 199,216,230 | 255,168,128 | 42,46,96 |
| Atmosphere Decay | 106,128,150 | 120,70,120 | 14,16,40 |
| Atmosphere Glare | 0.3 | 2 | 0 |
| Atmosphere Haze | 1.2 | 2.2 | 1.4 |

Night stays indigo, not black (art-style rule 4). The raft core and lantern lights do the saturation at night.
At night, give loot and water a faint glow (as 99 Nights does with ponds). Check on a phone at quality level 1–3
before calling it done: Future without shadows must still read.

---

## 2. UI METHOD: how the hits build HUD and menus

What they do (simulators, 99 Nights, Fisch, 100 Days, Grow a Garden):
- **Icons are pictures, not emoji or font glyphs.** Each item gets a rendered 3D picture of the real in-game model:
  a 3/4 view, one light from the top-left, a thick dark outline (4–6 px at 256 px), a soft drop shadow down-right,
  and a transparent background. Every icon in a game uses the same angle, light, outline and shadow, so the set looks
  like one family. HUD symbols (settings, close, map) are simple white silhouettes with a dark stroke.
- **Buttons are chunky and "3D"**: a vertical gradient (light top, darker bottom), a thick dark outline, a white shine
  on the top half, and a darker "lip" under the button that it presses down into. Colour = meaning: green go/confirm,
  yellow/gold buy/reward, red close/danger, blue info, purple rare.
- **Fonts**: chunky rounded fonts with a dark outline: `FredokaOne` and `LuckiestGuy` (simulators, Grow a Garden),
  `GothamBlack`/`BuilderSans ExtraBold` for clean numbers (Fisch-style), and handwritten fonts for big story banners
  (99 Nights: `PermanentMarker`-like, ?). Text is almost always white or cream with a 2–3 px dark stroke.
- **Panels** have a theme: 100 Days = a scrapbook/journal (paper, tape, polaroids); Grow a Garden = wooden signs (?);
  Fisch = dark translucent panels with rarity-coloured text. Ours: a **waterlogged ship's log + wood/rope frame**.
- **Slot bar**: 4–6 square slots at bottom-centre, a dark see-through fill, a thin light outline, a big icon, a
  count badge at the bottom-right ("x12"), a rarity colour strip, and the selected slot grows and gets a gold outline.
- **Currency counter**: a pill at the top, with the icon *bigger than the pill* overlapping its left edge, a big
  outlined number, and a small green "+" that opens the shop. On gain: the number counts up and the icon bounces.
- **Phones**: thumbstick bottom-left (Roblox's own), **one big action button bottom-right** (90–110 px), the hotbar
  bottom-centre, a vertical column of 3–4 square icon-only menu buttons at the left middle, and currency top-centre or
  top-right. Nothing in the top-left 60 px (Roblox buttons): use `ScreenGui.ScreenInsets = CoreUISafeInsets`.

### Recipe in Roblox terms (one main button)
```
Holder (Frame, transparent, Size {0,220},{0,72}; UIAspectRatioConstraint 3.05; UIScale for phones)
 ├ Shadow  (Frame, black, BackgroundTransparency 0.55, Position +0,+6 px, UICorner same as Body)
 ├ Lip     (Frame, darker shade e.g. 30,120,40, Position +0,+5 px, UICorner)          <- the "3D" bottom edge
 └ Body    (TextButton/ImageButton, BackgroundColor3 = white so the gradient shows)
     ├ UICorner      CornerRadius = UDim.new(0, 14)  (or 0.3 scale for pills)
     ├ UIGradient    Rotation 90, Color = (120,230,90) top -> (44,170,56) bottom
     ├ UIStroke      ApplyStrokeMode Border, Thickness 3.5, Color 18,60,24 (or 20,22,30), LineJoinMode Round
     ├ Shine         (Frame, white, Size {1,-10},{0.45,0}, Position top, BackgroundTransparency 0.7,
     │                UICorner, UIGradient Transparency 0.6 -> 1 top-to-bottom)
     ├ Icon          (ImageLabel, 52x52, left, the item render; its own drop shadow = a copy in black at 0.6, +3 px)
     └ Label         (TextLabel, FontFace FredokaOne or LuckiestGuy, white, TextScaled + UITextSizeConstraint 34,
                      UIStroke ApplyStrokeMode Contextual, Thickness 2.5, Color = dark shade)
Press: tween Body +4 px down over the Lip and UIScale 0.95 (0.06 s), back 0.1 s, plus a click sound. Hover: UIScale 1.05.
```
- **Slot**: 72x72 (`UIAspectRatioConstraint 1`), fill `15,20,30` at 0.35, `UICorner 12`, `UIStroke 2` white at 0.5;
  selected = stroke `255,205,60` thickness 3 + UIScale 1.1; count badge = LuckiestGuy 18 px white with a 2 px stroke;
  rarity strip = a 6 px bar at the bottom in the rarity colour (art-style rule 7).
- **Panel**: body `22,34,52` with a gradient to `14,22,36`, `UICorner 18`, `UIStroke 4` `8,12,20`; a header ribbon
  = a 9-slice wooden plank image (`ScaleType Slice`) with LuckiestGuy title text; a red round X close button at the
  top-right corner, overlapping the edge.
- **Rarity glow on icons**: a radial "burst" ImageLabel behind the icon in the rarity colour, rotating slowly for epic
  and legendary.
- `UIStroke` can't be doubled, so a double outline = stacking two frames. UIGradient only colours white backgrounds.

### Icons: make our own consistent set (best), fill gaps from the Store
No free Creator Store pack covers all 18 of our icons in one style. Store search results are a mix of many artists
and fan uploads of other games' art. The cleanest path is **our own set from our own models**: render each item
mesh (Blender MCP `render_thumbnail_to_path`, or a Studio ViewportFrame snapshot) with one camera angle, one light,
a 5 px dark outline and a shadow, then upload. Or generate them all with one fixed AI prompt template ("stylized 3D
game icon of <item>, 3/4 view, thick dark outline, soft drop shadow, transparent background, painted texture").
Same template = same family. Use these Store icons in the meantime.

`ImageLabel.Image` needs the **image** id (`rbxassetid://<image id>`), not the decal/store id. Both are listed.
All are free (Store API `isFree: true`, checked 2026-12-09). Log each one in `docs/assets.md` before use.

**A. Painted "Icon Cartoon" set by srnatsuno**: one artist, painted semi-realistic RPG look. Closest to
"stylized-realistic". Checked by eye: backpack and log. The others are assumed to match (same series name).
| Our use | Store name | Decal id | Image id |
|---|---|---|---|
| backpack | Mochila de Viagem - Icon Cartoon | 76390132081586 | 88658578258778 |
| wood / plank | Pedaço de Tronco - Icon Cartoon (log) | 133042088548797 | 100551514231419 |
| book / journal | Livro Normal - Icon Cartoon | 126127448743957 | 116095676334956 |
| story book (alt) | Livro Mágico - Icon Cartoon | 82188590236969 | 134739159807573 |
| message / map | Pergaminho - Icon Cartoon (scroll) | 77415395006201 | 121588188091233 |
| build / tool | Machado Básico - Icon Cartoon (axe) | 135568071622630 | 108264550897418 |
| scrap / stone | Pedra de Mineração - Icon Cartoon | 98541363490753 | 94586468331489 |
| water bottle (alt) | Poção Azul - Icon Cartoon (blue flask) | 118357400144013 | 106759861992346 |
| coins / reward | Moedas 6x - Icon Cartoon | 75514256288186 | 93194852227171 |
| chest / loot | Baú de Moedas 24x - Icon Cartoon | 80952808218682 | 92466631235045 |

**B. "Outline 256" set by HerrorS2**: brighter cartoon with a thick dark outline (fish checked by eye). Good for fish.
| Our use | Store name | Decal id | Image id |
|---|---|---|---|
| fish | Fish Icon Outline 256 | 85854626150599 | 115778389886121 |
| fish (orange) | Fish Orange Icon 256 | 86391615485950 | 119402984481221 |
| fish catch / bucket | Fish Bucket icon outline 256 | 117493876530928 | 135601483445357 |
| build | Build Icon Outline 256 | 80600695735525 | 113114870583365 |
| crown / best | Crown 2nd Outline 256px | 132189655014471 | 125916107464931 |
| 1st place medal | Gold 1st Outline 256px | 100509739373450 | 131850500352755 |

**C. Single fill-ins** (mixed artists, **not checked by eye**, so check before use):
heart = Heart Icon (NyamusChan) 13321877133 / 13321877099 · water drop = Water Icon (NyamusChan, plain white drop,
seen) 13492318055 / 13492318033 · food = Meat or Hungry Icon (DesignWithMarko) 13312411605 / 13312411553 ·
backpack alt = Inventory Backpack icon (BloodTween, brown leather cartoon, seen) 12878997124 / 12878997112 ·
rope = rope icon (supperburnout280) 89441752171648 / 135134834531835 · scrap = Metal Scrap Icon
(thecoolestguyeverrrr) 77323697043874 / 99159071280587 · anchor = anchor icon (Mad3InHe0ven) 127887057596997 /
95130521350423 · compass = Compass Icon (19ua6) 125921655347214 / 114558098745262 · settings = Gear/Settings/Options
Icon (Mwystik) 7059346386 / 7059346373 · crew = People Icon (Svogic) 14761436246 / 14761436224 · sword (white
silhouette) = Sword Icon White (TheGhoulHunterHL2) 10708917087 / 10708917081 · hammer (white) = Hammer Icon White
(same artist) 10708916771 / 10708916762 · water (white) = Water Icon White (same artist) 10708894914 / 10708894898.
**Not found as a clean free icon:** plastic bottle, message-in-a-bottle, drumstick (searches returned other things).
Make these with Studio AI or the render method.
Off-Store free packs (would need a download, so a brother okays it): "Free Icon Pack" by gvesster (itch.io/BuiltByBit,
simulator style, commercial use OK), "Vector Icon Pack" by Zxgly (itch.io, 256 px PNG, no reselling), "Survival Icon
Pack" by bluc (itch.io). Read each licence first.

---

## 3. VIBES: borrowing what kids already love (vibe and archetype only, never names, characters or logos)

**Why 100 Days at Sea "feels like One Piece":** we found no official link or One Piece content in it. The feeling
comes from archetypes: a small crew sails **island to island**, each island is its own "arc" with its own boss
(Sand Worm, Ghost Captain, Lava Guardian, Frost Giant, Kraken, a Bermuda finale), there is a pirate class, doubloons,
a ship that grows, and "power" classes (Fire Mage, Ancient Squid) that feel like fruit powers. Roblox players also
show up already dressed as anime pirates (straw hats are common avatar items), and the game gives them a stage for it.

**How the other hits borrow:**
- **99 Nights**: "survive N days" (from Dead Rails/Raft-likes), missing-kid posters and a "true story" opening (the
  missing-poster horror of Stranger Things and found-footage), a deer monster in the woods that is spooky but goofy
  (Wendigo/forest-legend archetype), and a cult. It even took its sack-carry mechanic from Dead Rails.
- **Dead Rails**: its own tags say *Red Dead Redemption Zombies*. A western, a train run, zombies and a cure.
- **Fisch**: the creator names Stardew Valley's fishing as a big inspiration. Its events are famous sea myths:
  Megalodon, Kraken, a Loch Ness lookalike. Mutations make collecting feel like Pokémon shinies.
- **Forsaken**: Dead-by-Daylight-style asymmetric horror, with killers made from **Roblox's own legends** (1x1x1x1,
  c00lkidd, John Doe). Roblox memes count as "famous" too.
- **Steal a Brainrot**: built straight on the Italian brainrot memes. It hit a 25M concurrent-player record in 2025.
- Roblox's own 2025 review: "6-7" was the meme of the year, and *KPop Demon Hunters* drove huge search volume.

### 10 ideas for Sunny Bay (each = what it reminds of → what we add → where)
1. **Straw-brim captain hat + crew flag** (anime pirate crew). Every crew gets a frayed straw-brimmed captain hat for the
   leader and a **crew flag they design** (3 choices: duck, crab, sun) that flies on the raft mast and shows in the
   lobby. → lobby crew screen + raft mast. Cheap and very screenshot-able.
2. **Rubber-duck figurehead mascot** (a famous pirate ship's animal figurehead, plus the rubber-duck/Labubu-style
   collectible craze). Sunny Bay's "Great Duck Race" festival duck becomes the raft's prow figurehead. It upgrades
   (yellow → barnacle → gold) and quacks when you ram debris. → raft prow, Day 1. Our mascot for thumbnails.
3. **The fin that circles** (the 1970s great-white shark movie, 50 years old in 2025). A night event: one fin circles
   the raft closer each lap, with a slow two-note *heartbeat* sound cue (our own, not the film's music). The crew
   throws chum barrels away and lights flares. Beach signs: "BEACH CLOSED". → nights in open water; later a big shark
   miniboss mutated by Deepwell gunk.
4. **Drifter town on the water** (the floating trading town of the 90s ocean movie). A floating market lashed together
   from boats, a ferris-wheel float and billboards; traders, the crew's catch-up shop, rumours of the Last City.
   **Dry soil is the rarest trade item.** → mid-Act 1 hub between the harbour and downtown.
5. **Crab boss in a drowned seafood restaurant** (the famous undersea-cartoon burger joint and its money-loving crab).
   Shellback's lair = the sunk "Clam Shack" on the boardwalk. The fryer still bubbles, there is a giant clamshell
   cash register, and the crab is guarding the till. → Shellback's arena (match `docs/story.md`).
6. **Cursed crew under the moon** (the cursed-pirate movie crew that shows its true form in moonlight). Mimics look
   like normal floating junk or castaways by day. **In moonlight they show barnacle-skeleton forms with glowing
   eyes.** A ghost-ship night event: a drowned Deepwell supply boat with a lantern crew. → nights; ties into the mimic
   mystery.
7. **Star-path wayfinding and a living ocean** (the Polynesian ocean-voyage movie; the live-action remake is in
   2026). On clear nights a **constellation lights up and points to the next landmark** (no menu map needed: great
   for kids). Glowing manta rays swim under the raft. A late sail style = a crab-claw voyaging sail. Small mimics wear
   coconut and bucket "armour". → night navigation, sail cosmetics.
8. **The hatch and the lab** (the 2000s mystery-island show's research stations, plus the 80s kids-on-bikes lab
   horror). Deepwell's drowned **research hatches** on the seabed: flickering lights, a logbook, a countdown
   terminal, walkie-talkie static with dated messages. Each Act opens one hatch = one answer. → story clues (fits
   the "based on a true story" rule).
9. **"6-7" on the scoreboard** (the 2025 meme of the year). Shellback is a scoreboard crab: when it's hit, its
   scoreboard glitches through random numbers and sometimes lands on **6 7** while it does a two-claw shrug. A tiny
   Easter egg, zero cost, and kids will clip it. → Shellback fight. (Memes fade; keep it removable.)
10. **Concert-light night defence** (the 2025 K-pop demon-hunter movie: idols whose songs make a glowing barrier).
    The drowned boardwalk **bandshell** still has stage lights. Power it, and the crew does a 3-button rhythm
    "hype" moment that pulses a neon pink-purple ring around the raft core that pushes mimics back. → a boardwalk
    night event, or the core-light upgrade's look.
Also good but later: a giant kaiju silhouette walking on the horizon at night (the Act finale tease); a goofy
"Deepwell-mutated" rare fish line (sunglasses fish, sneaker fish: brainrot energy without the meme names); a
moustached plumber boss in overalls for Big Sal is already a famous video-game archetype, so keep him clearly
*ours* (a wrench, flood-pipe tentacles, no red cap, no "M").

Rules for all of these: vibe, colour and archetype only. No names, logos, theme songs or character designs from those
shows. Each idea must also make sense in a Gulf-coast beach town (art-style rule 14) and be learnable in 10 seconds.

---

## Sources
- Roblox Creator Docs: "Customize global lighting", "Enhance outdoor environments with Future lighting", "Atmospheric
  effects" (create.roblox.com/docs).
- DevForum: "Hyper realistic Lighting Settings?", "Tips on realistic lighting", "Cartoon lighting settings?",
  "Guide to Lighting" (2764787), "Lighting Settings For Cartoony Style", "Looking for feedback on my Fisch-style map".
- DevForum: "How To Make Semi-Skeumorphic UI" (1943325), "How to make UI styled for simulator" (2895762), "How to make
  a GUI (Part 1)" (3841093), "Simulator Icons, where can i find them" (2660795).
- DevForum Creator Spotlights: "The Story Behind 99 Nights in the Forest", "WoozyNate Makes a Splash with Fisch".
- Roblox newsroom: "Roblox Replay decoded" (Dec 2025: 6-7, KPop Demon Hunters); "Studio fidelity creator interviews" (2026-07).
- allthings.how (100 Days at Sea classes, islands, bosses); 100 Days at Sea fan wiki (pages.dev); earnaldo.com
  (Fisch visuals comparisons, low quality); Roblox game page tags for Dead Rails; pocketgamer.com, destructoid.com
  (Forsaken killers); sportskeeda.com, progameguides.com (Fisch Megalodon/Kraken/Nessie events); pocketgamer.biz,
  wikiwand (Steal a Brainrot records); itch.io / builtbybit.com (gvesster, Zxgly, bluc icon packs).
- Roblox Creator Store image search + public toolbox API (asset names, creators, image ids, isFree), 2026-12-09.
- Our own: `hands-on-2026-12-08.md`, `hands-on-2026-12-09-99nights.md`, `study-99nights.md`.
