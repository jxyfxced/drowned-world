# Flooded Gulf-Coast Florida — Master Reference & Realism Plan

**Project:** *100 Days in Sunny Bay* (`drowned-world`)  
**Scope:** Synthesis of the 5 owner-curated YouTube references + actionable art direction, lighting/post-processing specification, retention & fun-factor checklist, and zero-error resilience rules.

---

## 1. Synthesis of Owner YouTube References

| # | Video ID & Creator | Title | Core Lessons Applied to *100 Days in Sunny Bay* |
|---|---|---|---|
| 1 | [`lxYuIyjDqRc`](https://www.youtube.com/watch?v=lxYuIyjDqRc) — **SoftGuide** | *Every Common Roblox Error Code Explained in 2026* | Eliminate player-facing crashes and disconnects: prevent **Error 292** (mobile RAM spikes via quality-tiered lighting, bounded part counts, and LOD/streaming), guard against **Error 277/266** (network drops via idempotent remotes and safe DataStore retry/session-lock handling), prevent **Error 267/268** (never false-kick laggy mobile players from anti-cheat), and handle asset/place load failures cleanly with fallbacks. |
| 2 | [`vkEXLmRAQgs`](https://www.youtube.com/watch?v=vkEXLmRAQgs) — **Develuper** | *Make Your Roblox Game Look 10x Better With Lighting* | Lighting carries 80% of perceived game quality. Combine **Future / crisp GlobalShadows**, angled `GeographicLatitude`, tuned `Atmosphere` (`Density`, `Haze`, `Glare`, `Offset`, `Color`, `Decay`), dynamic `SunRaysEffect` (warm golden shafts at sunrise/afternoon, off at night), filmic `ColorCorrectionEffect` (subtle contrast + saturation + warm/cool tint shifts), and restrained `BloomEffect` so highlights and lanterns glow without washing out the frame. |
| 3 | [`IBt7nGXE3hk`](https://www.youtube.com/watch?v=IBt7nGXE3hk) — **Zyonic** | *How to Improve EVERY Metric in Your Roblox Game* | Optimize every funnel metric together: **CTR** (high-contrast sunlit coastal thumbnail with clear focal point & danger), **D1 Retention** (zero text walls, action in < 15 seconds, first craft/reward within 2–3 minutes), **Session Time** (layered 5-min, 15-min, and multi-day goals), **D7/D30 Retention** (rare late-game chase goals like the Deepwell Salvage Submarine across 100 days, daily quests, class/companion progression), and **Monetization** (fair convenience/cosmetics that never gate survival). |
| 4 | [`3bd8b-89GUI`](https://www.youtube.com/watch?v=3bd8b-89GUI) — **DatBoiEle** | *How to make ANY game REALISTIC \| ULTIMATE Tutorial \| Roblox Studio* | True realism comes from **real CC0 PBR materials** (Polyhaven/AmbientCG `ColorMap`, `NormalMap`, `RoughnessMap`, `MetalnessMap` via `SurfaceAppearance` / `MaterialVariant`), `EnvironmentDiffuseScale` + `EnvironmentSpecularScale` near `0.85–1.0` so wet surfaces and metal catch sky reflections, grounded foliage/environmental motion (wind-swaying palms, bobbing buoys, rolling ocean swells), and high-detail silhouette props rather than smooth plastic blocks. |
| 5 | [`XhyhNQkx69g`](https://www.youtube.com/watch?v=XhyhNQkx69g) — **DitchyDevelopments** | *How To INSTANTLY Improve Your Roblox Game Using AI* | Never ship raw first-pass AI output. Use AI iteratively as an accelerator—pair structured system architecture with custom 3D hero meshes, cohesive UI styling, layered audio, and hand-tuned lighting/post-processing so every asset looks intentionally art-directed for one unified world. |

---

## 2. Authentic Flooded Gulf-Coast Florida — Art & Theme Rules

*Sunny Bay* is a **flooded Gulf-Coast Florida town** (think Sarasota / Fort Myers / Keys coastal strip after a catastrophic permanent storm surge). Every biome, prop, vehicle, and POI must pass the **"Would this exist in flooded coastal Florida?"** test.

### 2.1 Architectural & Environmental Pillars
- **Flooded Gulf-Coast Boardwalks:** Sun-bleached honey-tan timber planks (`RaftPlanks` PBR), dark recessed plank seams, weathered piling posts with green-brown tide-line stains, coiled hemp ropes, rusted cleats, and warm amber pier lanterns.
- **Weathered Pastel Coastal Villas & Strip Plazas:** Sun-faded coral pink, seafoam mint, pale key-lime, warm stucco cream, and terracotta barrel-tile roofs—peeling paint, salt-streaked concrete, boarded hurricane shutters, and half-submerged lanais/balconies.
- **Rusted Shrimp Docks & Marinas:** Corrugated galvanized metal awnings, flaking marine-blue and oxide-red hull paint, hanging shrimp nets, crab traps, fuel pumps, ice chests, and Captain Lou's battered Gulf shrimp trawler.
- **Hurricane Debris & Flotsam:** Driftwood planks, cracked fiberglass skiffs, floating blue/orange plastic 55-gallon drums, uprooted street signs (*"EVACUATION ROUTE"*, *"HIGH WATER"*, *"NO WAKE ZONE"*), lawn chairs, and tangled fishing buoys.
- **Algae-Stained Seawalls & Drowned Streets:** Barnacle-crusted concrete seawalls, mossy tidal waterlines, submerged asphalt roads with faded yellow centerlines, crosswalks, curbs, and half-buried cars/delivery vans beneath 14–40 studs of Gulf water.
- **Mangrove & Palm Sandbars:** Shallow turquoise-sand shoals rising around POIs with leaning Sabal palms, twisted mangrove roots gripping the waterline, sea oats, and wind-swayed fronds.

### 2.2 Strict Theme Guardrails (What Belongs vs. What Doesn't)
| Keep (Authentic Gulf-Coast Florida) | Reject / Replace (Off-Theme) |
|---|---|
| **Deepwell Salvage Submarine** (yellow/weathered industrial coastal research & salvage submersible) | Military tanks, armored personnel carriers, or generic sci-fi mechs |
| Shrimp trawlers, fiberglass center-console skiffs, pontoon rafts, Coast Guard buoys | Medieval galleons, viking longships, or cyberpunk hovercraft |
| Hurricane shutters, pastel stucco, corrugated tin, treated boardwalk timber | Alpine log cabins, gothic stone castles, or neon-grid city blocks |
| Gulls, pelicans, coastal sharks, barracuda, abyssal deepwell mutants | Desert scorpions, arctic yetis, or fantasy goblins |

---

## 3. Realistic Lighting & Post-Processing Spec

Implemented in `src/client/Look.client.luau` (client-only, zero server cost, throttled at 10 Hz for smooth sky blending).

### 3.1 Core `Lighting` & PBR Balance
- **`GlobalShadows`:** `true` on Mid & High tiers (`false` only on Low tier <= 3 to protect phone FPS).
- **`GeographicLatitude`:** `26` (~26° N, Southwest Florida Gulf Coast) for an angled subtropical sun arc that casts long, grounded shadows across boardwalks and piers.
- **`EnvironmentDiffuseScale`:** `0.88` (day) → `0.62` (night) so PBR `SurfaceAppearance` materials receive rich coastal sky fill without washing out night dread.
- **`EnvironmentSpecularScale`:** `0.95` (day) → `0.78` (night), with `+0.05` golden-hour boost (clamped `0.75–1.0`) so wet algae, seawater, rusted iron, and submarine glass reflect the sun and horizon.
- **`ShadowSoftness`:** Crisp grounded shadows (`0.14`–`0.24` by day depending on quality tier, softening gently `+0.06` at dusk and `+0.10` at night, clamped `0.10–0.38`).
- **`ColorShift_Bottom`:** Subtle ocean-bounce fill (`RGB(34, 56, 72)` day, `RGB(52, 38, 50)` golden hour, `RGB(8, 12, 24)` night) to simulate sunlight reflecting up off Gulf water onto dock undersides.

### 3.2 `Atmosphere` (Humid Florida Coastal Air & Horizon Glow)
- **`Offset`:** `0.18` by day (luminous humid Gulf horizon while keeping foreground raft & docks crisp) → `0.08` at night (closing-in survival dread).
- **`Density`:** `~0.28–0.30` midday, `~0.34` golden hour, `0.38` night (blends smoothly to `FOG_DAY` on foggy mornings and yields to `RandomEvent` during Storms/Fog).
- **`Haze`:** `~1.15` humid coastal midday, swelling to `~2.15` during sunrise/sunset golden hour, dropping to `0.45` at night.
- **`Glare`:** `0.55` sunlit midday shimmer, peaking at `1.75` during golden hour, `0` at night and suppressed during dense FogDay.
- **`Color` & `Decay`:** Warm humid Gulf sky (`RGB(202, 228, 248)` / `RGB(174, 214, 242)`) by day, coral-amber (`RGB(255, 148, 102)` / `RGB(204, 102, 162)`) at golden hour, deep indigo-black (`RGB(14, 20, 36)` / `RGB(6, 10, 20)`) at night.

### 3.3 Post-Processing Stack (Phone-Safe Tiering)
| Effect | Low (Quality 1–3, Phones) | Mid (Quality 4–7 / Auto) | High (Quality 8–10) |
|---|---|---|---|
| **`SunRaysEffect`** | Disabled | Enabled by day/golden hour; **off at night & FogDay**. `Intensity` `0.09` midday → `0.20` sunrise/afternoon golden hour; `Spread` `0.62` → `0.82`. | Same dynamic curve, full crispness. |
| **`ColorCorrectionEffect` (`LookGrade`)** | Enabled (zero-cost shader) | Enabled: crisp subtle `Contrast` (`+0.08` day → `+0.10` golden hour → `+0.18` scary night), coastal `Saturation` (`+0.10` day/golden hour → `-0.12` moonlit night), warm sunlit day/golden tint → cool moonlit night tint. | Same filmic grade. |
| **`BloomEffect`** | Disabled | Enabled: `Threshold = 1.8`, `Size = 24`, `Intensity` `0.28` day → `0.40` golden hour/night (lanterns & water glints only). | Same. |
| **`DepthOfFieldEffect` (`LookFarBlur`)** | Disabled (except cutscenes) | Subtle far horizon blur (`FarIntensity = 0.14`, `FocusDistance = 135`, `InFocusRadius = 150`). | Subtle atmospheric far blur (`FarIntensity = 0.22`, `FocusDistance = 140`, `InFocusRadius = 150`); full rack-focus during cutscenes. |
| **`Terrain` Water** | Calm swells (`WaveSize 0.28`, `Reflectance 0.12`) | Rolling coastal swells (`WaveSize 0.36`, `Reflectance 0.16`) | Full swells + sun glints (`WaveSize 0.44`, `Reflectance 0.20`) |

---

## 4. Metric & Fun-Factor Checklist

### 4.1 Day 1 Instant Hook (0–3 Minutes)
- [ ] **0–15 sec:** Player spawns on their sunlit boardwalk raft overlooking flooded Sunny Bay—immediate visual landmark (beacon/pier/floating debris), zero walls of text.
- [ ] **15–90 sec:** Snag first floating hurricane debris/barrel with hook or swim; instant audio/VFX pop and first raft expansion or campfire fuel-up.
- [ ] **2–3 min:** First meaningful craft/upgrade + Captain Lou's shrimp boat horn or first POI sightline draws the player outward.

### 4.2 15-Minute Session Goals (Core Loop)
- [ ] **Day 1–3 Survival Cadence:** Clear Day (loot flooded villas, dive drowned streets, expand raft) vs. Night (lanterns glow, Safe-Zone Perimeter Ring warms/alerts, scary night ocean ambience & distant lightning).
- [ ] **Mid-Session Milestones:** Unlock water purifier / workbench tier 2, tame a coastal companion (gull/dog), open a sunken Dawn Chest or treasure bottle with Florida survivor notes, survive first Storm or Raid night.
- [ ] **Social & Solo Parity:** Solo players stay viable with companions/helpers; squads benefit from shared raft builds, crew roles/classes, and boss callouts.

### 4.3 Rare Late-Game Chase Across 100 Days (D7 / D30 Retention)
- [ ] **Deepwell Salvage Submarine:** Iconic multi-part late-game chase vehicle assembled/unlocked via deep-water salvage blueprints, rare Deepwell Rig drops, and boss trophies across Days 30–100—lets players dive deeper, haul heavier salvage, and flex mastery.
- [ ] **Escalating World Mysteries:** Unlock deeper flooded districts, decode survivor notes, defeat apex coastal bosses (e.g., Shellback / Deepwell threats), and complete the 100-Day survival badge & leaderboard climb.
- [ ] **Habit Loops:** Daily login streaks, rotating daily salvage quests, pet hats/tricks, and cosmetic raft deck trims.

### 4.4 Zero-Error Resilience Checklist (SoftGuide Error-Code Defense)
- [ ] **DataStore Safety (No Data Loss on Error 277/266):** Wrap every `GetAsync`/`UpdateAsync` in `pcall` with exponential backoff, session locking, `BindToClose` flush, and clean fallback defaults if DataStore is temporarily throttled.
- [ ] **Mobile Memory Ceiling (Prevent Error 292):** Enforce Low-tier graphics disabling shadows/bloom/rays/DOF on quality <= 3; bound client-spawned sea-floor props (`SEA_CITY.ViewRadius`) and particle rates; clean up temporary VFX/sound parts via `Debris` or `task.delay`.
- [ ] **Asset Load Resilience:** Never yield infinitely on `WaitForChild` for optional cosmetics or remote assets; fall back gracefully to procedural/default PBR geometry if a mesh/texture fails to load.
- [ ] **Network & Anti-Cheat Grace (Prevent Error 267/268):** Validate all RemoteEvents server-side with rate limits and sanity clamps rather than instant kicks; reject invalid payloads silently so high-latency mobile players are never falsely booted.
- [ ] **Clean Build & Diff Hygiene:** Verify every change with `rojo build` and `git diff --check` before shipping.
