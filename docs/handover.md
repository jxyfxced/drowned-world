## Current handover — 2026-12-16 (FRESH CHAT RESUME STATE)

> **QUICK RESUME FOR NEW CHAT:**
> - **Active Repo & Branch:** `C:\drowned-world` on branch `dev` (pushed & synced to `origin/dev`; **do NOT use** `c:\Users\glory\Downloads\drowned-world\drowned-world` which is a stale Dec 8 `main` copy!).
> - **Two Roblox Places:**
>   1. `Drowned World - Dev Test` (`placeId 91938005733697`) — has **ALL 8 uploaded & verified CC0 PBR Displaced models** saved in `ReplicatedStorage.Assets`: `CoastalSurvivorHut` (`89188928022045`), `AnimalDriftwoodDen` (`106332798999693`), `AlgaeRustedSeawall` (`101501434663366`), `BrokenCoastalPier` (`106472873154167`), `RustedMarineClutter` (`125956051072177`), `StormCoastalPalm` (`81049844920313`), `CoastalTornRoof` (`103226036616911`), **`SalvageSub` (`91072525913851`)**.
>   2. `100 Days in Sunny...` (`placeId 96344394954453`, tile with Glowjaw logo) — **REAL main game** (needs those 8 approved asset IDs inserted into `ReplicatedStorage.Assets`, Rojo sync from `C:\drowned-world`, and owner `Alt+P` Publish).
> - **Immediate Next Tasks for New Chat:**
>   1. Insert all **8 approved CC0 PBR models** (IDs listed above) into `100 Days in Sunny...` (`96344394954453`) `ReplicatedStorage.Assets` once the owner opens it, then save so the owner can `Alt+P` Publish.
>   2. Optional: re-export `CoastalHouseFacade.fbx` as smaller `<8 MB` GLB/FBX for Open Cloud upload (already wired in `CityView.client.luau` with fallback).
>   3. Optional next art batch: more Flooded Florida CC0 PBR props (mangrove roots, rusted highway road signs, half-sunk shrimp boat) using the Reference Agent + Reference-Checker QA Agent loop.
> - **Permanent Owner Rules (NEVER break):**
>   - **Auto-push `dev` to `origin/dev`** whenever verified (never push `main`, never Publish).
>   - **Reference Agent + Reference-Checker QA Agent** workflow: read `docs/research/master-references-2026-12-16.md` & `docs/research/florida-flood-master-plan.md`; always use real CC0 Poly Haven PBR (`art/blender/pbr_library/`) + Blender `Subdivision`/`Displace` + direct `Image Texture -> Principled BSDF` (zero Mix/Math nodes!) + 3-view visual check before exporting.
>   - **Co-Op Flooded Florida Story Survival (NOT Battle Royale):** No PvP killing, no boat hijacking, free cross-crew revives, dual-POV ghosted boss phasing, 15s post-boss shield.
>   - **Mobile-first optimization** (prevent Error 292 RAM crashes, smooth 50–60 FPS, clean non-overlapping touch UI).
>   - **ElevenLabs human voices only** (do not replace voices/plot unless asked).

- **Latest on `dev` (2026-12-16 Dual-POV Boss Phasing, 15s Post-Boss Shield, Co-Op No-Battle-Royale Overhaul — PUSHED to `origin/dev`):**
  1. **Dual-POV Ghosted "Soul" Boss Phasing (`Config.BOSS_PHASING`, `BossPhaseView.client.luau`, all 6 boss services):**
     - Outsiders visiting another crew's active boss fight see the boss, its client look, its fighters (`ActiveBossRaft`), and its telegraphs as transparent grayish see-through souls with outlines (`LocalTransparencyModifier = 0.68` / `0.88`).
     - Fighting crew members ALSO see wandering outsiders within `135` studs as transparent grayish see-through souls (`0.72`) so nobody can body-block or distract them. Zero stuck ghosts on fight end.
  2. **15-Second Post-Boss Invulnerability Shield (`GearService.GrantPostBossShield`, `IsSafe`, `Hurt`, `BossPhaseView.client.luau`):**
     - Winning any boss fight grants every fighter in the winning crew 15 seconds of server-authoritative invulnerability (`PostBossSafeUntil`), cyan protective `Highlight`, and compact `"🛡 BOSS SHIELD · 15s"` HUD pill so campers cannot hurt them.
  3. **Multi-Crew Isolation & Co-Op Story World (`DownedService.luau`, `BoatService.luau`, all 6 boss services):**
     - Hardened all 6 boss services (`UpdateBossService`, `HoodBossService`, `BossService`, `FireBossService`, `BigYellowService`, `FinService`) so cross-crew hits and boss AoE never leak between crews.
     - Upgraded `DownedService.luau` to **Free Cross-Crew Good Samaritan Revives** (any of the 25 survivors can revive any downed stranger for free + earn `+15 Coins / +1 Scrap`, or `+25 Coins` + higher heal with a Medkit).
     - Disabled Battle-Royale boat hijacking (`BoatService.luau` `onPick` gated off in Co-Op mode) so 25 players share Flooded Sunny Bay cooperatively.
  4. **Verified:** `rojo build default.project.json` PASS, `git diff --check` CLEAN, pushed to `origin/dev`.
- **Latest on `dev` (2026-12-16 Flooded Florida Salvage Sub, Realistic Lighting, Mobile Optimization & Playtest UI/Gun Bugfix Swarm — PUSHED to `origin/dev`):**
  1. **Reference Agent + Realistic Florida Lighting (`docs/research/florida-flood-master-plan.md`, `Look.client.luau`):**
     - Synthesized all 5 new YouTube references (*Lighting 10× Better*, *Make ANY Game Realistic*, *Improve EVERY Metric*, *Common Roblox Error Codes*, *Improve Using AI*) into `florida-flood-master-plan.md`.
     - Upgraded `Look.client.luau` with golden-hour Florida `SunRaysEffect`, filmic `ColorCorrectionEffect` (`LookGrade`), humid Gulf-Coast `Atmosphere` (`Glare`/`Haze`/`Offset`), restrained `BloomEffect`, and tiered `DepthOfFieldEffect` (disabled on Low/mobile for FPS).
  2. **Replaced Out-of-Place `MilitaryTank` with Florida-Authentic `SalvageSub` (`Config.luau`, `BoatSim.luau`, `BoatService.luau`, `Boat*.client.luau`, `Dive.client.luau`, `ModelPreview.luau`, `ItemInfo.luau`, `Icons.luau`, `RaftService.luau`, `OwnerAdmin*`, `art/blender/scripts/build_salvage_sub_pbr.py`):**
     - Hard-to-earn late-game **Deepwell Salvage Sub** (`RaftLevel = 8`, `Scrap 60, Rope 20, Plank 30, Plastic 25`), diving/surfacing down to `SEA - 28` with seafloor clamping, air-tight cabin (`InSubmarine = true`, oxygen refilled), twin underwater bow `SpotLight` beams, `SubSonar` shockwave pulse + cyan ring VFX, backwards-compatible save migration for legacy `"MilitaryTank"`, and visually-verified Displaced CC0 PBR model ready at `art/blender/exports/SalvageSub.fbx` (`4.58 MB`, `9,604 tris` — queue for Open Cloud upload next time Studio is open).
  3. **Mobile-First Optimization (`LiteMode.client.luau`, `PlaceLod.client.luau`, `SeaFloorView.client.luau`, `MobileHud.client.luau`):**
     - Auto-enables smart `LiteMode` on touch-only mobile devices or sustained `< 32` FPS (disables shadows/post-effects, caps `ParticleEmitter.Rate <= 25` to prevent Error 292 RAM crashes); tightened mobile LOD (`65%`) & `SeaFloorView` (`55%` part budget & `0.25s` throttle); cleaned up `MobileHud` thumb-zone `UISizeConstraint` sizing, `ZIndexBehavior.Sibling`, and auto-hide on `PanelOpen`/`InLobby`/`InCutscene`.
  4. **Fixed All 3 Owner Playtest Bugs (`Gun.client.luau`, `HeldPose.client.luau`, `FirstPersonArms.client.luau`, `ThirdPersonAim.client.luau`, `AlienBlasterFace.client.luau`, `Swim.client.luau`, `UiTheme.luau`, `LobbyExtras.client.luau`, `HudLayout.client.luau`, `HudScale.client.luau`, `InventoryPanel.client.luau`, `Controls.client.luau`, `LobbyHud.client.luau`, `LobbyRetention.client.luau`):**
     - Fixed **Settings/menus not opening at sea** (root cause: `LobbyExtras` fired `onLobby()` on `PanelOpen` and immediately closed `Settings` on the same frame!), fixed `DisplayOrder`/`ZIndexBehavior.Sibling`, and tightened oversized panels with `UISizeConstraint` & `PanelFit()`.
     - Fixed **AlienBlaster underwater → swim-boost → surfacing bug** (`ThirdPersonAim` no longer locks `AutoRotate` in water, `FirstPersonArms` stops flickering, `AlienBlasterFace` persists original `BlorpBaseSize` so parts never shrink, `Swim` stops `Kick`/`Jab` on exit).
     - Fixed **stuck straight-out gun arm on tool switch** (removed stiff `HoldAnim` loop in `Gun.client.luau`, added natural bent-elbow braced tactical stance in `HeldPose.client.luau` & `FirstPersonArms.client.luau` that resets all joint `Transform`s immediately on tool switch/water/unequip).
  5. **Verified by dedicated Reference-Checker QA Agent:** `rojo build default.project.json` PASS, `git diff --check` CLEAN, zero tank leftovers, pushed `dev` to `origin/dev`.
- **Latest on `dev` (2026-12-16 Anti-Exploit, Weapon/Boss Progression Balance, Cutscene Cinematography Overhaul & PBR House Kit — PUSHED to `origin/dev`):**
  1. **Anti-Exploit Security Pass (`GunService.luau`, `GearService.luau`, `HoodBossService.luau`, `UpdateBossService.luau`, `BossService.luau`, `CraftingService.luau`):**
     - Patched `NaN`/`Inf` Vector3 aim-vector exploits in `GunService` (`isFiniteVec3`), guaranteed fake-headshot `hitPos` crit exploit on Big Sal (`HoodBossService`), punching bleachers/telegraphs to damage Shellback/Iggy (`BossService` `isBossBodyPart`), downed players hitting Update Bosses (`CanAct.Check`), lobby/cutscene weapon/crafting bypasses, and added server-side `Hold` rate limits.
  2. **Weapon/Gun Curve & Tiered Boss Armor Progression (`Config.luau`, `GearService.luau`, `BossService`, `HoodBossService`, `UpdateBossService`):**
     - Rebalanced `GEAR_WEAPONS` (`ButterKnife 1.0 → SalsWrench 3.5`) and `GUNS.List` (starter `AlienBlaster` `1.05 / 0.22s` → `Pistol 2.0` → `PipeBlaster 3.2` → `PumpShotgun 4.2` → `ScopedRifle 6.0` so the free starter blaster no longer out-DPSes end-game rifles by 5.5×).
     - Added data-driven `Config.BOSS_ARMOR` (Tier 1 Early `1.0×`, Tier 2 Mid `0.55×/0.85×/1.0×`, Tier 3 Late/Day 100 `0.35×/0.65×/1.0×`, min 1 dmg) so bosses reward gearing up without ever hard-locking skilled players.
  3. **Cutscene Cinematography & Editing Overhaul (`Cutscenes.luau`, `Cutscene.client.luau` — 100% of human ElevenLabs voices, captions & story intact):**
     - Eliminated zoom-in → zoom-out → zoom-in reversals across `Intro`, `IntroShort`, and all boss reveals (`Boss1`, `HoodBoss`, `Neon`, `BigMardi`, `Scorchbill`, `SpecimenX`, `BigLid`, `OldToot`, `Iggy`, all 6 `Intro<UpdateBoss>`, `Fin`, `Glowjaw`, `Rescue*`, `AirDrop`), enforcing 45°–85° motivated shot-size/angle progression, smooth `Sine`/`Quad`/`Out`/`Continuous` camera easing, dip-to-black only on true scene/time shifts, and fixed `shotBlendFromCf` frame-ordering.
  4. **Modular Blender CC0 PBR House Kit (`build_coastal_house_pbr.py`, `CityView.client.luau`):**
     - Uploaded & verified `CoastalTornRoof` (`103226036616911`, 46/46 PBR) into `ReplicatedStorage.Assets` (7 total Displaced CC0 PBR models live in `ReplicatedStorage.Assets`) and wired both `CoastalTornRoof` and `CoastalHouseFacade` (auto-binding hook with clean fallback; `CoastalHouseFacade.fbx` ready in `art/blender/exports/` for Studio Import 3D after Open Cloud returned a transient Unknown Error) onto all 14 coastal town houses.
  5. **Verified & Pushed:** Live Studio playtest (`0` script errors), `rojo build default.project.json` PASS, `git diff --check` CLEAN, pushed `dev` to `origin/dev`.
- **Latest on `dev` (2026-12-16 3-Lane Swarm Overhaul — 6 Uploaded CC0 PBR + Displace Models, World Dressing, PBR Lighting, Zero-Bug Audit & Retention/Pacing Polish — PAUSED for playtest):**
  1. **6 True-3D CC0 PBR + Displace Models Uploaded & Verified in `ReplicatedStorage.Assets` (`Drowned World - Dev Test`):**
     - **Batch 1 (`build_coastal_pbr_kit.py`):** `CoastalSurvivorHut` (`89188928022045`, `12.7×15.1×10.7` studs, 33/33 PBR), `AnimalDriftwoodDen` (`106332798999693`, `10.5×5.6×8.7` studs, 11/12 PBR + dark burrow), `AlgaeRustedSeawall` (`101501434663366`, `12.3×5.7×7.1` studs, 8/8 PBR).
     - **Batch 2 (`build_coastal_pbr_kit_batch2.py`, direct `Image Texture → Principled BSDF` wiring for 100% auto-embedded Diffuse+Normal+Roughness):** `BrokenCoastalPier` (`106472873154167`, `11.0×5.2×5.1` studs, 40/40 PBR), `RustedMarineClutter` (`125956051072177`, `7.1×2.1×6.0` studs, 9/9 PBR), `StormCoastalPalm` (`81049844920313`, `10.3×12.7×10.1` studs, 22/22 PBR).
     - All 6 visually checked in Front/Side/3-Quarter Blender renders (`art/blender/renders/`), grounded at `minY == 0`, `Anchored = true`, `CastShadow = true`.
  2. **World Dressing & PBR Shadow/Specular Lighting (`CityView.client.luau`, `Look.client.luau`):**
     - Deterministic per-town scatter pass in `CityView.client.luau` auto-binding all 6 `ReplicatedStorage.Assets` models onto uneven above-water sandbars, coastal shorelines, house yards, and waterlines via `Terrain` raycast + `GetBoundingBox()` grounding (`>= 115` stud keep-out from raft starts, house footprint exclusion).
     - Upgraded `Look.client.luau` with `GeographicLatitude = 26`, full PBR IBL (`EnvironmentDiffuseScale` `0.65–0.85`, `EnvironmentSpecularScale` `0.78–1.0`), coastal `ColorShift_Bottom` bounce, and crisp shadows while keeping night dark/moody for survival tension.
  3. **Zero-Bug Audit & Retention/Pacing Polish (`UpdateBossService.luau`, `TerrainShapeService.luau`, `NightHunterService.luau`, `RaftService.luau`, `ObjectiveCard.client.luau`, `NightCall.client.luau`, `docs/research/master-references-2026-12-16.md`):**
     - Fixed NaN `CFrame.lookAt`/`.Unit` edge cases across `UpdateBossService`, `NightHunterService`, and `RaftService` auto-turrets; fixed `UpdateBossService` stagger coroutine race (`b.token += 1`) & `staggerAccum` leak; made turret `lastFire` weak-keyed; added `ReadVoxels` nil/div-by-zero guards in `TerrainShapeService`; fixed Glowjaw solid-land spawn avoidance & `SubmergeWake` cleanup; fixed `ObjectiveCard` lobby/cutscene visibility leak & `NightCall` Day 1 nil-day guard.
     - Added D1 onboarding 3-step starter milestone dots + animated progress bar + audio pop (`ObjectiveCard.client.luau`) and crisp *99 Nights* dusk/nightfall cues (`"Night falling!"`, `"Back to light"`, `"Stay in light!"`, `"Fire is out!"` in `NightCall.client.luau`).
  4. **Verified:** Live Studio Playtest in `Drowned World - Dev Test` (`0` script errors across 144 console lines), `rojo build default.project.json` PASS, `git diff --check` CLEAN.
- **Latest on `dev` (2026-12-16 CC0 PBR + Blender Displace Coastal Kit, Uneven Above-Water Terrain & Rolling Waves — PAUSED for visual review):**
  1. **Real CC0 Photo-Scanned PBR + Blender `Subdivision`/`Displace` Pipeline (`CLAUDE.md`, `art/blender/REFERENCE_WORKFLOW.md`, `art/blender/pbr_library/`, `art/blender/scripts/build_coastal_pbr_kit.py`):**
     - Downloaded 6 real 1K CC0 Poly Haven PBR packs (`weathered_brown_planks`, `wood_peeling_paint_weathered`, `rusty_corrugated_iron`, `concrete_moss`, `rock_pitted_mossy`, `brown_mud_rocks_01` — full Diffuse/Normal/Roughness/Displacement maps) into `art/blender/pbr_library/`.
     - Built, 3D-displaced, 3-view rendered (`art/blender/renders/`), visually checked, and exported 3 lived-in flood-weathered `.fbx` models to `art/blender/exports/`: `CoastalSurvivorHut.fbx`, `AnimalDriftwoodDen.fbx`, and `AlgaeRustedSeawall.fbx`.
  2. **Uneven Above-Water Coastal Terrain & Rolling Waves (`TerrainShapeService.luau`, `Config.luau`):**
     - Lifted `TerrainShapeService` `yMax` to `surface + 14` to sculpt natural uneven coastal sandbars, mossy rock outcrops, grassy hummocks, and tidal mudbanks along the outer rims of places (strictly clear of building interiors via `cap` and raft lanes via `StartClear`).
     - Lifted `LOOK_QUALITY` `WaveSize` from flat `0.12/0.15` to `0.28 / 0.36 / 0.44` and `LOOK_WATER_WAVE_SPEED` to `8.5` so the ocean visibly rolls and catches sunlight/shadows.
  3. **Verified:** `rojo build default.project.json` OK, `git diff --check` clean, 3-view Blender renders verified and ready for user review before Studio upload.
- **Latest on `dev` (2026-12-16 Urgent Update Boss Grounding Fix, Weld-Snap Skin Fix & Mandatory Reference Pipeline — PAUSED for playtest):**
  1. **Fixed All 6 Update Bosses Buried in Lair Floors (`UpdateBossService.luau`, `UpdateBosses.client.luau`, `UpdateBosses.luau`, `BossKit.luau`):**
     - Root cause: `UpdateBosses.client.luau` welded each Blender PBR boss skin to the server `Body` part and then called `look.skin.model:PivotTo(at)` where `at` sat at floor level (`b.top`), slamming the vertical center of every Blender model into the deck/turf (burying Putt-Putt's legs & lower shell ~10 studs underground). Server `BodyOffset` was also unscaled (`1.0×` vs `1.35×` `BodySize`), and `Weak`/`Death` poses pushed bosses `-0.6` to `-1.2` studs below the floor. Additionally, measuring `skin.model:GetBoundingBox()` immediately after `BlenderSkin.Attach` before welds stepped read the template's saved world Y instead of anchor space.
     - Fix: Added shared bounding-box grounding (`UpdateBosses.BottomOffset`, `UpdateBosses.GroundedCFrame`, `BossKit.GroundOffset`, `BossKit.FloorY`). Server now classifies walkable floor surfaces (`Deck`, `Green`, `Pool`, `PoolCoping`, `Crater`, `Nest`, `Line`, `SlimeScar`) vs tall collidable obstacles, scales `BodyOffset`/`WeakOffset` by `1.35×`, raycasts `floorTopY` on spawn and every chase/rush/leap tick, pushes bosses clear of walls/towers/huts/trucks/crates, and guarantees `bossMinY >= floorTopY + 0.25`. Client now welds each `1.35×` Blender skin to a client-only `SkinAnchor`, immediately snaps welded parts to `cf * w.C0` before measuring `skinBottomOffset = math.max(bbSize.Y * 0.5, pivotY - (bbCF.Position.Y - bbSize.Y * 0.5))`, lifts every frame to `floorTopY + skinBottomOffset + 0.25`, drives `BlenderSkin.Drive` animations, removes negative-Y floor sinks on `Weak`/`Death`, and upgrades all 6 stand-in `SHAPES` with full visible legs/feet normalized to `minY == 0`.
  2. **Locked In Mandatory Side-by-Side Reference & Animation Pipeline (`CLAUDE.md`, `art/blender/REFERENCE_WORKFLOW.md`):**
     - Added permanent rule requiring real reference images + front/side/3-quarter Blender renders + side-by-side visual check before exporting/uploading any 3D model, and real video/motion references before authoring/exporting any animation.
  3. **Pending MCP 3D FBX Upload (Blocked on Studio MCP Permissions / Open Cloud Auth):**
     - All 6 `.fbx` files are ready (`C:\drowned-world\art\blender\exports\coastal_palm_solid.fbx`, `keeper_rigged.fbx`, `glowjaw_rigged.fbx`, `coastal_supply_crate.fbx`, `rusted_marine_drum.fbx`, plus `C:\drowned-world\art\blender\scripts\real\military_tank.fbx`), and `ReplicatedStorage.Assets` in Studio (`placeId: 91938005733697`) currently has 0 children.
     - `open_cloud_invoke` returned: (a) `Could not read C:\drowned-world\art\blender\exports\coastal_palm_solid.fbx` (directory not yet approved in Roblox Studio Assistant Settings → MCP Permissions), and (b) `Header x-api-key has a value too long. Maximum length is 4480 characters.` on scope probe. Once approved/fixed in Studio, upload and insert into `ReplicatedStorage.Assets`.
  4. **Verified:** `rojo build default.project.json` OK, `git diff --check` clean, all 6 bosses verified `bossMinY = floorTopY + 0.25 >= floorTopY`.
- **Latest on `dev` (2026-12-16 Blender 5.3.0 Rigged PBR Pipeline, FP Weapon Mechanics, 3D Seafloor Terrain, 1-Year Flooded Decay & Solid Palms — PAUSED for playtest):**
  1. **Headless Blender 5.3.0 Rigged PBR Asset Pipeline (`art/blender/scripts/build_sunny_bay_exports.py`, `art/blender/exports/`):** Built and exported 5 PBR-textured (Albedo/Normal/Roughness maps embedded + saved in `art/blender/exports/textures/`) `.fbx` models ready for Studio Import 3D:
     - `art/blender/exports/keeper_rigged.fbx` (full humanoid armature + lantern bone)
     - `art/blender/exports/glowjaw_rigged.fbx` (hinged jaw, lure stalk/bulb, pectoral fins & multi-segment undulating spine/tail armature)
     - `art/blender/exports/coastal_palm_solid.fbx` (thick closed-cap ringed-bark curved trunk, coconuts, 10 dense layered fronds)
     - `art/blender/exports/coastal_supply_crate.fbx` (weathered planked crate, timber framing, iron straps, brass latch)
     - `art/blender/exports/rusted_marine_drum.fbx` (55-gallon rusted steel marine drum with rolling hoops & bung caps)
  2. **Realistic FP Arm Rigging & Weapon Mechanics (`Config.luau`, `FirstPersonArms.client.luau`):** Adjusted `FP_VIEW` shoulders (`1.12, -1.08, 0.22`), `ArmScale` (`0.84`), and two-handed `Gun` pose for natural bent elbows without stiff hyper-extension; added mechanical `Slide`/`Bolt`/`Pump`/`Nozzle` kickback on every shot and a full magazine-out → seat → rack-slide reload animation (`R` / Controller `X`).
  3. **3D Underwater Seafloor Terrain Sculpting (`TerrainShapeService.luau`):** Upgraded Roblox Terrain voxel sculpting with multi-octave ridges, rocky coastal ledges (`Rock`/`Basalt`), dark deep-basin silt (`Mud`), wet sandy shoals (`Sand`), and sloped underwater terrain shelves under all 14 coastal houses so foundations anchor cleanly into real sculpted seabed.
  4. **True 1+ Year Flooded Architecture, Dressed Keeper Lair & Glowjaw Anti-Clipping (`CityView.client.luau`, `UpdateBossService.luau`, `NightHunterService.luau`):** Extended every coastal house's submerged lower walls & foundations down to `SEA - 36` with partially collapsed storm-torn roofs, exposed broken timber rafters, fallen roof scraps, splintered planks, and seafloor kelp. Dressed The Keeper's lighthouse gallery with broken stone seawalls, shattered crates, rusted winch machinery & damaged keeper's hut. Added terrain raycast anti-clipping (`isSolidLand` / `steerAroundLand`) to Glowjaw so it orbits and breaches around solid sandbars instead of clipping through terrain.
  5. **Solid Thick Ringed-Bark Palm Trees (`CityView.client.luau`, `ChopService.luau`):** Auto-binds `ReplicatedStorage.Assets.CoastalPalm` when imported, enforces `CanCollide = true` thick solid trunks on `TreeLook` & islet palms, and upgraded fallback palms to thick `2.9`-stud tapered ringed trunks with coconuts and 8 dense layered fronds.
- **Latest on `dev` (2026-12-16 Bug-Fix, Boss Power, ElevenLabs Voice & Cutscene Continuity Pass — PAUSED for playtest):**
  1. **ElevenLabs Human Voices Only & Smooth Cutscene Continuity (`Cutscene.client.luau`):** Preserved ElevenLabs recorded takes (`Config.CINEMA.Voice.mom_radio = rbxassetid://124537129014621`) via `CineSound.Line` and removed robotic `AudioTextToSpeech` (`Voice.Prefetch`/`Voice.Say`) fallback during cutscenes. Added silky dip-to-black transitions (`~0.32s`) between separate story beats, smooth match-cut camera glides (`0.35s`) within continuous beats, and `ProximityPromptService.Enabled = false` while any cutscene plays (restored on exit).
  2. **Difficulty-Tiered Boss Power Overhaul (`Config.luau`):** Significantly buffed HP, attack damage, and phase cadence across every boss tier: Early-Tier (`Fin` 1,000–2,200 HP, `Big Yellow` 1,250–2,800 HP), Mid-Tier (`Big Sal` 2,400 HP + 60% Comeback = ~3,840 effective HP, `Big Lid` 1,600/player, `Old Toot` 2,400/player, all 6 Update Bosses 2,200–5,400 HP with 50% enrage threshold), and Late-Tier / Day 100 (`Neon` 4,500 + 900/crew, `Big Mardi` 2,400/player, `Scorchbill` 2,600/player, `Specimen X` 3,200/player, `The Scoreboard` 4,800 solo, `Iggy Rex` 6,300 solo).
  3. **Eliminated ContentId Asset-Type Mismatch Errors (`JointRig.luau`):** Skipped `PreloadAsync` and `SpecialMesh` assignment for `SkinOnly` Blender rigs (`Shellback`), eliminating all 7 legacy `CreatureParts.Shellback` ContentId type-mismatch errors on startup.
  4. **Fixed Blank/Dark CraftPanel 3D `ViewportFrame` Previews (`CraftPanel.client.luau`, `ModelPreview.luau`):** Set `ZIndexBehavior = Enum.ZIndexBehavior.Sibling` on `CraftPanel`, recentered preview models at origin inside `WorldModel`, tuned camera FOV/distance to fill ~75% of each tile at a crisp 3/4 angle, and added bright front-3/4 studio lighting (`Ambient = RGB(236, 242, 248)`).
  5. **Replaced Remaining Raw Primitive Blocks (`PlaceService.luau`, `DebrisService.luau`, `SalLair.luau`, `CutsceneSets.luau`):** Upgraded `Search Supplies` chests to timber-lidded iron-strapped crates with brass latches, dressed fallback floating debris with rusted barrel hoops & timber battens, replaced Big Sal's smooth blue pier drums/barrels with ribbed rusted steel marine drums, and replaced Grandpa Joe's plain phone & seawall railing with a detailed metallic/lit phone and weathered timber railing.
- **Latest on `dev` (2026-12-15 Course-Correction & Restoration Pass — PAUSED for playtest):**
  1. **Restored Full Game-Start Story Intro Cutscene (`Cutscenes.luau`):** Restored the full original `Config.STORY_OPENING` `Intro` and `IntroShort` cutscenes from `7951ddc` (all scenes, sets, cameras, `TownWide`, title card, voice lines, and final raft glide). Applied the tight, seamless 2-shot (`~3.8s`) rule strictly to pre-fight boss encounter cutscenes (`Boss1`, `HoodBoss`, `NeonIntro`, `BigMardiIntro`, `ScorchbillIntro`, `SpecimenXIntro`, `BigLid`, `OldToot`, `Iggy`).
  2. **Restored Real 3D Blender PBR Models & Fixed Tiny Model Scales (`HeldPbr.luau`, `BoatService.luau`, `DebrisService.luau`, `WakeBlink.client.luau`, `ModelPreview.luau`, `Config.luau`):** Added `HeldPbr.PreloadAll()` to load & replicate all 14 real Blender PBR held models (`Net`, `Axe`, `Crowbar`, `FishingRod`, `Spear`, `Machete`, `SalsWrench`, `BoatHook`, `HarpoonGun`, `NailGun`, `BigSack`, `LifeJacket`, `BarnacleArmor`, `ButterKnife`) and 3 PBR boats (`Airboat`, `Dinghy`, `JetSki`) into `ReplicatedStorage.HeldPbr` / `BoatPbr`. Fixed `DebrisService.heldNet()` so it never permanently caches the primitive fallback and scales the real 3D Net to `1.35×`; wired `WakeBlink.client.luau` and `ModelPreview.luau` to clone real 3D Blender PBR MeshParts first. Scaled up `BUILDING_DRESS.Meshes` (`~1.35×`), Glowjaw (`20→26`), Dogs (`2.9→3.6`), Big Mardi (`26→34`), and Scorchbill (`22→30`).
  3. **Harbor-Quality Coastal Architecture in `CityView.client.luau`:** Upgraded all 14 enterable coastal houses/shops with `BD_WhiteSiding`/`BD_WhiteStucco` MaterialVariants, pitched slate roofs with cream eaves & ridge beams, timber corner posts + iron corner plates, framed doorways & shuttered windows, striped awnings, timber porches on seafloor pilings with warm lanterns, Harbor-framed fascia signs, real 3D `DressPbr` rooftop AC/Dish/Tank & `JunkMeshes` Crate/Tyre props, and trimmed the 207-piece random junk clutter down to sparse coastal drift.
  4. **Overhauled & Scaled Up All Enemy/Boss Lairs (`SalLair.luau`, `UpdateBossService.luau`, `BigYellowService.luau`, `FinService.luau`):** Expanded Big Sal's roof to `74×46` + `64×34` fortified pier with `10`-stud twin ramps, corrugated barricades, Harbor-style lit warning sign, Hollow leak puddles, and a multi-part half-sunk delivery van. Scaled all 6 Update Boss lairs (`WavePool`, `IceHouse`, `Windmill`, `HoseTower`, `CartCorral`, `Gallery`) to `1.45×` with perimeter lanterns, entry ramps, Harbor warning signs, and detailed coastal set-pieces; upgraded Big Yellow's bus lot and Fin's pool with coastal siding/stucco, entry ramps, warning signs, and bitten surfboard.
- **Latest on `dev` (2026-12-15 Urgent Server Boot Fix — PAUSED for playtest):**
  - Fixed two Luau syntax errors introduced in `0fcb142` / `760b67f` that crashed server startup before `ReplicatedStorage.Remotes` or the world could initialize:
    1. `src/shared/Config.luau`: Moved `COASTAL_TOWN` cleanly after `CITY_GRID`'s closing `},` so `CITY_GRID` keeps `CausewayHeight`/`Trail*`/`*Meshes` and no extra `},` closes `Config` prematurely.
    2. `src/shared/Cutscenes.luau`: Removed stray duplicate `},` right after `HoodBoss` that closed `Cutscenes.Defs` early.
  - Updated `src/server/Main.server.luau` to create `ReplicatedStorage.Remotes` at the very start of server boot before requiring/initializing any service, preventing client `WaitForChild("Remotes")` hangs.
- **Latest on `dev` (2026-12-15 Flooded Coastal Town Overhaul, Sunken Seafloor, Seamless Cutscenes & Real Boss Combat — PAUSED for playtest):**
  - **Phase 1 (`0fcb142`):**
    1. **Organic Flooded Coastal Town (Zero Grid / Zero Floating Tape) (`Config.luau`, `CityView.client.luau`, `CityData.luau`, `MapDraw.luau`):** Replaced the 11×9 straight-grid checkerboard and `RoadTransparency = 0.86` water-tape strips with `Config.COASTAL_TOWN` — 5 organic curved/angled boulevards & a broken elevated Coastal Overpass (solid weathered asphalt, curbs, sidewalks, faded dashed lane lines, crosswalks, tilted streetlamps, fallen signs) connecting **Beachfront Villas**, **Downtown Main Street**, **Industrial Harbor**, **Collapsed Overpass**, and **Lighthouse Point**. Scaled town radius to `1920` studs and updated `CityData` / `MapDraw` to render rotated organic roads & buildings accurately on minimap and big map.
    2. **14 Large, Multi-Room, Fully Enterable & Lootable Houses (`Config.luau`, `CityView.client.luau`, `PlaceService.luau`):** Replaced 75 un-enterable dummy boxes with 14 much larger (`46–58` stud) multi-room coastal villas, diner, hardware/bait/gas shops with collidable floors/walls, wide open doorways & broken rear windows, entry ramps from the water, interior room dividers & furniture, dark waterline algae/moss staining, barnacles & kelp below waterline, and **server-backed supply chests (`PlaceService.luau`)** inside every house.
    3. **Realistic Sunken Seafloor Ruins (`CityView.client.luau`):** Heavy objects (rusted sedans, appliances, heavy steel shipping crates, concrete highway rubble, fallen street signs) rest naturally sunk on the ocean floor (`SEA - 18`) surrounded by swaying kelp & barnacles; only buoyant props (beach balls, foam coolers, palm fronds) drift on top.
    4. **Scaled-Up Story-Driven Lairs (`SalLair.luau`, `UpdateBossService.luau`):** Scaled up Big Sal's roof (`60×38` block, `52×28` deck, wider `8`-stud ramps, expanded arena bounds) and Update Boss lairs (`1.32×`) with environmental storytelling (wrench gouge marks, `"KEEP OUT · SAL'S ROOF"` barricade sign, half-sunk delivery van wreckage, algae waterline, sunken seafloor rubble).
  - **Phase 2 (Two Seamless Cutscenes & Real Scaled-Up Boss Combat):**
    1. **Two Tight, Seamless Cutscenes (`Cutscenes.luau`, `Cutscene.client.luau`):** Consolidated the Intro into a tight `6.0s` aerial sweep over the flooded town gliding smoothly into the player's live camera, and tightened Boss Reveal intros (`Boss1`, `HoodBoss`) to `~3.6s` dramatic glides into the lair. Added smooth `0.65s` camera entry blending (`entryCf:Lerp(cf)`) to match the smooth exit glide, kept PC/Controller/Mobile skip, and silenced `PlayerModule` warnings.
    2. **Scaled-Up Bosses & Real Action Combat (No "Hit Little Circles") (`BossHitArrow.client.luau`, `HoodBossService.luau`, `UpdateBossService.luau`, `BossService.luau`):** Removed the bouncing `"HIT! ▼"` target-circle arrow gimmick while keeping hit-flash, camera shake, and victory loot fountain. Scaled up Big Sal (`1.38×`) and Update Bosses (`1.35×`). Enabled direct body, head (`1.5×` bonus crit multiplier), and limb hit detection across guns, Blorp Blaster, and melee with damage-driven **Stagger / Interrupt** mechanics that cancel boss charge-ups and briefly stun/recoil the boss.
- **Latest on `dev` (2026-12-15 Harbor Visuals, 3D Previews, Crew-Style UI & Milestone 3 Military Tank — PAUSED for combined playtest):**
  - **Phase 1 (`f6d8660`):**
    1. **Textured 3D Harbor Signs & Connected Gateway (`LobbyWorld.luau`):** Replaced every plain white/smooth lobby sign with weathered wood planks, dark timber framing beams, corner iron plates/bolts, rope lashings, and warm overhead sign lighting. Replaced the disconnected white arch with a weathered-timber **`100 DAYS IN SUNNY BAY`** harbor gateway with hanging warm lanterns and continuous boardwalk decking physically connecting the spawn deck, gateway, paired boards, shops, and Play Domes into one unified dock.
    2. **Cohesive Side-by-Side Lobby Pairing (`LobbyWorld.luau`):** Paired **`DAILY QUESTS`** (`-96, 72`) & **`TOP DAYS`** (`-72, 68`) side-by-side on the left boardwalk terrace, **`TOP WINS`** (`72, 68`) & **`YOUR STATS`** (`96, 72`) side-by-side on the right terrace (both clear of Play Domes), and **`WHAT HAPPENED TO SUNNY BAY`** (`56, 106`) & **`COMPANION SHOP`** (`66, 134`) cleanly side-by-side on a shared boardwalk terrace with warm post lights.
    3. **Bold Outlines on Bottom-Dock Icons (`LobbyHud.client.luau`, `Icons.luau`):** Wired `CHARMS`, `CLASSES`, and `COMPANIONS` to baked bold-outlined sticker icons (`Sparkle`, `Crown`, `Paw`) and added 4-way dark ink outlines for non-sheet fallback images so all dock icons match `Quests`, `Badges`, `Calendar`, and `Settings`.
    4. **Live 3D `ViewportFrame` Previews (`ModelPreview.luau`, `CraftPanel.client.luau`, `LobbyRetention.client.luau`, `InventoryPanel.client.luau`, `Toolbar.client.luau`):** Built `Shared.ModelPreview` rendering live 3D `ViewportFrame` thumbnails with dark `UIStroke` borders and studio lighting for all 13 modular raft stations, 8 companions, Military Tank (auto-cloning imported FBX when present), boats, tools/weapons, raft pieces, and charms across Crafting Bench, Companion Shop, Charms, Daily Login, Hotbar, and Inventory.
    5. **Crew-Matched Coastal UI Overhaul (`UiTheme.luau`, `LobbyRetention.client.luau`, `LobbyHud.client.luau`, `LobbyExtras.client.luau`):** Kept `Crew` as the gold standard and added `UiTheme.PlankTexture` + `UiTheme.CrewBanner`. Overhauled **Companion Shop**, **Sunny Bay Charms**, **Badges**, **7-Day Daily Login**, **Create Party**, **Case File Corkboard**, and **Codes** into chunky weathered-wood frames with plank seams, glossy gold top pill tabs, ocean-blue outlined banners, coral-red circular `X` close buttons, recessed trays, cream/gold-bordered cards, and bold outlined `UiTheme.Chunky` buttons.
  - **Phase 2 (Milestone 3 — 3D Military Tank & Amphibious Polish):**
    1. **Auto-Bind Imported `military_tank.fbx` (`BoatService.luau`, `Config.luau`):** Automatically clones `ReplicatedStorage.Assets.MilitaryTank` (fallback `ReplicatedStorage.MilitaryTank`), normalizes scale to 16 studs and waterline offset, binds cleanly to the hull, and falls back to an upgraded procedural PBR amphibious tank model if the FBX isn't imported yet.
    2. **Amphibious Buoyancy & Beach Driving (`BoatSim.luau`, `BoatService.luau`, `BoatView.client.luau`):** Added `BoatSim.SurfaceY` and `Amphibious = true` handling so the Military Tank floats steadily on open water (`WaterlineOffset`) and drives smoothly onto shallow/land beaches (`GroundOffset`, `MaxClimb = 14`), blocking only steep walls/buildings.
    3. **4-Seat Controls, Smooth Turret Yaw & Cannon Firing (`BoatService.luau`, `BoatView.client.luau`, `BoatHud.client.luau`, `Boat.client.luau`):** Wired Driver + Turret Gunner (`Seat1`, `"Man Turret"`) + 2 Passengers (`Seat2`, `Seat3`), smooth camera-tracked turret yaw & recoil (`TankTurret`), server-authoritative splash cannon (`TankFire`, PC `F` / Controller `R2` / Mobile `FIRE` button + blast VFX), role-aware hints, and Vehicle Slipway `OwnerSpawn` support.
- **Latest on `dev` (2026-12-15 Surgical Fix Pass — PAUSED for playtest):**
  1. **Fixed Blank Tan Modal Bug (`LobbyHud.client.luau`, `LobbyRetention.client.luau`, `LobbyExtras.client.luau`):** Set `ZIndexBehavior = Enum.ZIndexBehavior.Sibling` on all 3 lobby `ScreenGui`s (previously defaulted to `Global`, causing parent parchment frames at `ZIndex = 20..25` to cover their own children!). Corkboard, Companion Shop, Charms, Daily Login, Create Party, Codes, and Badges now render all headers, cards, photos, buttons, and `X` close buttons crisply on top.
  2. **Fixed All Lobby 3D World Overlaps (`LobbyWorld.luau`, `LobbyHud.client.luau`):** Moved **Companion Shop** to `(98, 118)` completely clear of `WHAT HAPPENED TO SUNNY BAY` (`58, 92`); moved **Top Days** (`-76, 68`), **Daily Quests** (`-100, 74`), **Top Wins** (`76, 68`), **Your Stats** (`100, 74`), and their benches strictly outside both Play Domes; hid the redundant top-center `THE DOCK` HUD label so 3D `PRIVATE` / `EVERYONE` dome signs never overlap.
  3. **Clean Flat Raft Wood Floor (`RaftTrim.client.luau`):** Removed all 4 corner posts/pegs, raised wooden border rails, and rim curbs sticking up above the raft floor surface (buoyant waterline pontoons stay strictly underneath lower-deck edges).
  4. **Reorganized Lobby Bottom Dock vs. Right-Side Icons (`LobbyHud.client.luau`, `LobbyExtras.client.luau`):** Bottom dock now has ONLY 3 compact outlined no-background buttons (**Charms**, **Classes**, **Companions**); right-side icon group holds **Quests**, **Badges**, **Calendar** (wired to 7-Day Daily Login Streak with ready `!` indicator), and **Settings** with zero duplicates.
  5. **Fixed Swapped Hotbar Icons (`Icons.luau`, `ItemInfo.luau`, `Config.luau`):** Restored `"⚓"` → `"Net"` so **Net** displays the Net icon (moved `MarinaHelm` to `"⛵"`), and changed `Crowbar` icon from `"🔩"` (Gear/Scrap) to `"🔧"` (Crowbar/Wrench tool icon).
- **Latest on `dev` (2026-12-15 Playtest Polish — Phases 1 & 2, PAUSED for playtest):**
  - **Phase 1 (`10c2f72`):** Merged the duplicate *"What Happened to Sunny Bay"* popup (`StoryBoard.client.luau` disabled) into the single **Sunny Bay Case File Corkboard** (`LobbyHud.client.luau`), moving all 4 `Config.STORY_BOARD.Panels` press photos onto its pinned `CLASSIFIED` cards. Restyled the lobby-only bottom dock (`BADGES`, `CLASSES`, `CHARMS`, `COMPANIONS`, `DAILY GIFT`) to compact no-background icons + outlined labels (`UIStroke`). Expanded `Config.CLASSES` to **24 distinct classes** (`Free → 1,500 💎`) with a server-authoritative **2-hour Timed Class Shop Rotation** (`Config.CLASS_SHOP`, live countdown timer in Roster). Raised all open-face class hats/hoods/crowns in `JobLook.luau` cleanly above eyes/faces. Added permanent warm nighttime interior lighting (`SurfaceLight` + front-left key + front-right fill) in `BoathouseBooth`. Centered Marina Play Domes (`PadX = { -26, 26 }, PadZ = 34`), moved **Daily Quests** cleanly to the left of **Top Days**, moved **Your Stats** to the right of **Top Wins**, and upgraded the **Companion Shop** with a glowing marquee, awning lights, and 4 live animated 3D display companions (`SunnyCrab`, `ReefTurtle`, `MiniShark`, `BabyBlorp`) plus `CharacterAdded` follower sync.
  - **Phase 2 (Water-Only Raft Spawns, Double-Water Fix, Underwater Night Monster, Uniform Planks & Icon Audit):**
    - **Strict Open-Water Raft Spawn (`RaftService.luau`):** Added `isOpenWaterSpot` + `pickOpenWaterSpot` validating `>= 64 stud` clearance against every `Places.MapList()` landmark/island/boss lair, `Workspace:GetPartBoundsInBox` solid land/building/windmill parts above waterline, and `Terrain:ReadVoxels` solid terrain above waterline, spiraling outward into open deep water if needed.
    - **Double Water Layer Fix (`WaterLevel.client.luau`):** Skipped the duplicate flat `Sea` part plane whenever `Config.LOOK_TERRAIN_WATER` is enabled so diving underwater transitions through one seamless Roblox Terrain water surface.
    - **Underwater Night Monster (`NightHunterService.luau`):** Upgraded Glowjaw to actively submerge (`SURFACE - 2.35` with sine glide + `SubmergeWake` bubble-ripple cues) while stalking/circling and breach upward to `SURFACE + 0.55` to lunge/strike.
    - **Uniform Wood Planks (`Config.luau`, `RaftDeck.client.luau`, `RaftLook.client.luau`, `RaftTrim.client.luau`):** Tightened honey-tan plank warmth variation to `±3` uniform rectangular boards and removed ropes and little corner lanterns from the raft deck.
    - **Global Icon & Label Audit (`Icons.luau`, `ItemInfo.luau`):** Fixed mismatched icon aliases (`⚓` → `Sailboat` instead of `Net`, `DeckPump` → `Splash` instead of `Bus`, `BigSack` → `Bag`, `Crowbar` → `Wrench`, `Net` → `Net`, plus all 13 new modular stations & `MilitaryTank`).
- **Latest on `dev` (2026-12-15 Raft Base Overhaul — Phases 1 & 2, PAUSED for playtest):**
  - **Phase 1 (`d6c9f13`):** Upgraded `RaftDeck.client.luau`, `RaftTrim.client.luau`, and `Config.RAFT_DECK_LOOK` from muted gray-brown to sunlit honey-tan boardwalk planks (`RGB(186, 144, 98)` ±10 warmth variation) with crisp recessed dark-brown seam grooves, flush/level tops for stations, weathered timber perimeter rim curbs, buoyant waterline pontoons, and visually distinct riveted coastal steel + yellow/black hazard-striped corner plates on Reinforced & 2nd-Deck tiles. Added the dynamic client-rendered **Glowing Safe-Zone Perimeter Ring** (`RaftLook.client.luau`, `Config.SAFE_ZONE_RING`) floating just above the water around the raft's expanding footprint (warm amber in calm, pulsing crimson during raids or boss proximity, dimmed when the Marina Generator is offline).
  - **Phase 2 (Modular *100 Days in Sunny Bay* Raft Base Stations & 4-Tab Build Menu):**
    - Built crisp 3D multi-part PBR models mounted on yellow/black hazard-striped steel base pads ([StationModels.luau](file:///C:/drowned-world/src/shared/StationModels.luau)) with server-authoritative **Raft Level 1–10** progression (`Config.RAFT_PROGRESSION`) and gameplay interactions in `RaftService.luau` & `CraftingService.luau`: **Marina Helm & Outboard Bridge**, **Scrap Compactor / Salvage Grinder**, **Sunny Bay Blueprint Board** (live Raft Level 1–10 display + upgrade), **Galley Grill Tripod** (animated ember/smoke VFX), **Green Cargo Shipping Container**, **Blue Steel Crew Bunk Frame**, **Vehicle Slipway & Yellow Marina Crane** (recalls/launches boats & Amphibious Tank via `BoatService.OwnerSpawn`), **Coast Guard Radar Tower & Bay Map Table** (continuously spinning dish + bay scan), **Marina Generator / Fuel Rig** (boosts Safe-Zone Ring & powers turrets), **Armored Boathouse Cabin** (enclosed coastal shelter + exterior ladder to 2nd deck), **Armory Workbench**, and **Mounted Auto-Turrets** (**Harpoon Turret** Lvl 5, **Plasma Turret** Lvl 8 — placeable on 1st or 2nd deck, server-authoritative target acquisition, barrel swivel, damage cooldowns, and neon tracer VFX).
    - Reorganized `CraftPanel.client.luau` & `Config.CRAFT_TABS` into 4 clean tabs (**Deck & Hull**, **Core Stations**, **Defenses**, **Vehicles & Shelter**) with Raft Level requirements, descriptions, resource costs, and full PC + Controller (`L1`/`R1` tab switch, `A` craft) + Mobile support.
- **Latest on `dev` (2026-12-15 Lobby Pass 2 — Phases 1 & 2 + Boathouse Fixes, PAUSED for playtest):**
  - **Phase 1 (`6eea915`):** Expanded `Config.CLASSES` to all **16 iconic Sunny Bay classes** (`Salvager`, `Diver`, `Engineer` Free; `Medic` 60, `Chef` 90, `Torchbearer` 140, `Harpooner` 180, `Buccaneer` 240, `Commando` 300, `Admiral` 400, `Abyss Knight` 500, `Pyro Mage` 600, `Cryo Warden` 650, `Tide Titan` 800, `Blorp Trooper` 950, `Dreadnought` 1,200 💎; 1–5★ rarity) with 8 `Featured = true` Marina pedestals and all 16 live 3D-previewable in the Boathouse Roster. Overhauled `JobLook.luau` with contrasting PBR materials (`Fabric`, `Metal`, `Leather`, `Glass`, `Neon`, `Ice`), multi-part headwear, expressive faces/beards/visors, layered pauldrons/capes/shoulder cannons, detailed signature weapons, and subtle glowing particle auras on 4★–5★ heroes. Fixed all 4 playtest Boathouse Showcase UI/lighting issues: hid `THE DOCK`, `PRESS PLAY TO START`, `PLAY`, `Crew`, `LobbyExtras` right buttons, bottom dock, and `TEST` whenever `PanelOpen` is true; removed the legacy floating left `Classes` button; switched Boathouse backdrop to darker weathered oak + deep navy with front-left key lighting (eliminating backlight washout); centered `SUNNY BAY ROSTER` `ViewportFrame` portrait framing so hats never clip. Merged duplicate `Config.CODES`.
  - **Phase 2 (Full Lobby Retention Loop — Companions, Charms, Medallion Badges, 7-Day Login, Create Party & Marina Boards):**
    - **Companions (`JobsService.luau`, `LobbyWorld.luau`, `LobbyRetention.client.luau`, `CompanionFollower.client.luau`):** Wired bottom-dock `COMPANIONS` + physical wooden Marina **Companion Stall** (`CompanionStall` prompt) to a parchment Crate Shop with 4 crates (`Harbor` 40, `Reef` 80, `Sunken` 140, `Alien Crash` 200 💎) showing exact drop-rate odds & 1–5★ stars, server-authoritative rolls (+40% duplicate 💎 refund), and 8 equippable 3D floating/following companions (`Sunny Crab`, `Reef Turtle`, `Pelican`, `Mini Shark`, `Neon Jelly`, `Baby Blorp`, `Coral Golem`, `Lava Snail`).
    - **Sunny Bay Charms:** Expanded bottom dock to 5 buttons (`BADGES` | `CLASSES` | `CHARMS` | `COMPANIONS` | `DAILY LOGIN`). Added rotating **Charm Shop** (`Hook`, `Blade`, `Hearth`, `Turbo Fin`, `Rifle`, `Boat`) with live `MM:SS` stock timer + `MY CHARMS` Tier `I / II / III` upgrades.
    - **Medallion Badges Book + `SHOW OFF` Nameplate Pin (`LobbyExtras.client.luau`, `ProgressService.luau`, `LobbyService.luau`):** Parchment book with left category tabs (`Survival`, `Islands & Bosses`, `Combat`, `Raft & Craft`), circular medallions with 1–5 difficulty dots, and a `SHOW OFF` button pinning the selected earned badge onto the player's overhead lobby nameplate.
    - **7-Day Daily Login Streak:** Upgraded `DAILY LOGIN` into a 7-card pinned parchment streak board (`Day 1` → `Day 7`: Diamonds, Day 2 `Sunny Crab`, Supply Bonus, Day 7 Prestige + `Pelican`) with live streak count and `HH:MM:SS` countdown.
    - **Create Party Modal & Marina Boards (`LobbyService.luau`, `LobbyWorld.luau`, `LobbyRetention.client.luau`):** Added parchment **Create Party** modal on Play Dock launch pads (`NORMAL` / `HARDCORE`, Crew Size `1–5`, optional Custom Seed, Hardcore Challenge Tiers `1–6` with HP/hunger/Diamond multipliers) and placed physical wooden **Daily Quests** (3 quests with live progress bars & 💎 rewards) and **Your Stats** boards in the Marina Hub.
- **Latest on `dev` (2026-12-15 Lobby Pass 1 — Phases 1 & 2, paused for boss playtest before Pass 2 Companions & Medallion Badges):**
  - **Phase 1 (`78649d7`):** Replaced stiff class NPCs with classic blocky Roblox hero rigs (`JobLook.luau`) featuring layered 3D coastal/survival gear, unique hero idle poses, and smooth breathing/sway (`JobLook.AnimateHero`) for all 8 classes (`Salvager`, `Diver`, `Engineer`, `Medic`, `Hunter`, `Torchbearer`, `Gunner`, `Commander`) with 4-level mastery & 1–5 star rarity (`Config.luau`). Built the warm wood-paneled **Sunny Bay Boathouse Showcase Booth** (`JobsService.luau`, tag `ClassShowcaseBooth`) with unobstructed pedestals (rope railing strictly behind pedestals), optional server-authoritative Diamond mastery skip, and full weathered-wood & parchment nautical Class UI (`LobbyHud.client.luau`) with live 3D camera tween, drag/right-stick 360° spin, `SUNNY BAY ROSTER`, `LVL 2/3/4 MASTERY` bar, pinned starter gear + stacked perk cards, and PC/Controller/Mobile controls.
  - **Phase 2 (Unified Bottom Dock, Case File Corkboard, `CODES`, `INVITE`, `DAILY GIFT`):** Replaced scattered edge buttons with a unified wooden-framed bottom lobby dock bar right beneath `PLAY` (`BADGES`, `CLASSES`, `COMPANIONS` Pass 2 hook, `DAILY GIFT` with live server-synced 24h countdown / claim). Added the closable weathered-wood **Sunny Bay Case File Corkboard** modal (4 tilted `CLASSIFIED #1–4` cards linked by red string, shown once on first lobby join & re-openable at the dock noticeboard) plus top-bar `CODES` (server-validated `SUNNYBAY`, `DAY100`, `BLORP` in `Config.CODES` & `JobsService.luau`) and `INVITE` (`SocialService:PromptGameInvite`).
- **Latest on `dev` (2026-12-15 Milestones 1 & 2, paused for boss playtest before Milestone 3 `military_tank.fbx`):**
  - **Milestone 1 (`1f7b4c9`):** Punched up Blorp Blaster bio-organic finish (`GunLook.luau`, `GunService.luau`, `AlienBlasterFace.client.luau`: electric cyan-teal skin, coral-magenta shell contrast, brighter neon-lime nozzle/goo, glossy reflectance; zero changes to animation/spring/re-equip). Nudged top-left `TEST` button higher/sleeker (`0, 14, 0, 58`, `68x34`) in `OwnerAdmin.client.luau`. Confirmed `rbxassetid://203785492` is not in `src/` (only exists on an external Studio place instance).
  - **Milestone 2 (Sunny Bay Marina & 8-Class Showcase):** Replaced the cramped glass bleacher shop with an open sunlit curved semi-circle of 8 elevated 3D class pedestals (`JobsService.luau`, `LobbyWorld.luau`) on weathered wood boardwalk decking with coastal timber-post + nautical rope railings, warm dock lanterns, tropical palms, glowing class accent rings, thematic pedestal props, floating nameplates, and proximity prompts. Defined all 8 survival classes (**Salvager, Diver, Engineer, Medic, Hunter, Torchbearer, Gunner, Commander**) in `Config.luau` + `JobLook.luau` (with `RigId` 3D avatar reuse + full passive perk lines), and upgraded `LobbyHud.client.luau` to a 2×4 accented card grid with full PC, Controller (D-pad/L1/R1/A/Y/B), and Mobile support.
- **Latest on `dev` (2026-12-15 Fixes 1–4, awaiting boss playtest before Lobby Overhaul):**
  1. **Blorp Blaster re-equip, smooth face & muzzle:** Fixed intermittent FP re-equip misorientation/detachment (`FirstPersonArms.client.luau` now prefers `HandGrip` with rest `BaseC1` from `Gun.client.luau`, derives child offsets from welds instead of world CFrames, never classifies guns as bundles/tilted melee, and debounces rebuilds on late-replicating parts/welds). Replaced abrupt `Head_*` snap-cuts in `AlienBlasterFace.client.luau` with squash-and-stretch crunch-in → elastic settle transitions, continuous idle breathing, walk/run reactions, smooth exponential eye-tracking, and smooth `Nozzle` open/close while shooting — working in both FP and TP (`Config.GUNS.BlasterFace`).
  2. **Boss crash fix (`UpdateBossService.luau`):** Guarded nil `m.Name` across `spots`, `lane`, `ring`, and `cloud` using `moveKey` fallback from `b.c.Pattern`, preventing `attempt to concatenate nil with string` when Gulp or other update bosses attack.
  3. **Third-person hold-only ADS (`ThirdPersonAim.client.luau`):** Verified strictly hold-only on PC (RMB), Controller (L2), and Mobile (hold `AIM` button); scoped gun check to real guns (`Tool == "Gun"`), prevented overlap with `ScopedRifle` (`RifleScope`), binoculars (`LensUp`), and cutscenes (`InCutscene`), and stopped touching FOV once restored to base.
  4. **Owner TEST button (`OwnerAdmin.client.luau`):** Removed the `UserInputService.TouchEnabled` gate on `openButton.Visible` so the top-left `TEST` button appears reliably on PC, Controller, and Mobile for `Jalealking12` / `game.CreatorId` / Studio.
- **Branch:** `jxyfxced-binoculars-exit-fix-591`. History through `1a1f8b0`: Tasks 1–9 are implemented; recorded task commits include Task 4 `b812061`, Task 5 `c134d2d`, Task 6 `df9eb0c`, Task 7 `f518e45`, Task 8 `a0212c3`, and Task 9 `e433854`. Head `1a1f8b0` adds the smaller, forward-gripped Blorp Blaster, rapid plasma fire and arcing Glob Shot, the owner-only PC/controller/mobile test menu for `Jalealking12`, and the guarded IntroGoals controls lookup.
- **Local 360° 3D assets ready for Roblox Import 3D:** `art/blender/scripts/real/alien_gun.fbx` and `art/blender/scripts/real/military_tank.fbx`.
- **Next Agent Priority Queue:**
  1. Fortnite/PUBG/GTA-style third-person over-the-shoulder aim: 75° hip / 58° ADS FOV, right-shoulder offset, center-crosshair convergence, hitmarkers, Q/R1 Glob Shot, and PC/controller/mobile support.
  2. Full Lobby & Classes overhaul: replace cramped bleachers with open Sunny Bay Marina pedestals and eight distinct 3D classes — Salvager, Diver, Engineer, Medic, Hunter, Torchbearer, Gunner, Commander.
  3. Wire uploaded `alien_gun.fbx` and `military_tank.fbx` over procedural fallbacks; fix the invalid `rbxassetid://203785492` icon warning.
- **Strict rules:** Git + `rojo build` + `git diff --check` only. Never use Studio Multi-Edit to mirror diffs; never call Close Place/Open Place; never leave background Rojo servers running. Use 360° 3D models only (no 2D), `--!strict` Luau, tunables in `Config.luau`, and owner `Jalealking12`.

**QUESTION FOR THE BOSS (2026-12-14, updated run1 15:07):** guns2 set is uploaded and wired (242e868); blaster head = v7 (my pick). Still waiting on you: publish (queue: Iggy, Big Yellow, Big Sal, Glowjaw, Old Toot, 4 bases), or name the next job.

**DONE 2026-12-14 (API session 13): talk page voice lock removed** (boss: "delete all voice security locks"). tools/talk: no more voice print check, access code, red padlock, "danger word" code or set-up screen; any line that starts with "Claude" (or typed text, or a mic tap) goes straight to the agent. Kept: the loudness gate (ignores far/quiet voices), the "Claude" wake word, the this-PC-only origin check. Server restarted (an open page reloads itself on restart). Tested: /events reports unlocked, page serves, /send no longer has a 423 lock path. NOT tested: speaking to it (needs him at the mic). Swim + intro order were already fixed in session 12 (a8e9786 on dev); the published game still has the old scripts until dev is published. Note: the money counter shows $0 left of the promo (spent 128.99 of 99.23). **Next:** boss publishes dev, then a "Play our game" session.
**DONE 2026-12-14 (API session 12): swim + intro order + talk page** (boss: "can't swim, I'm walking on water"; "waking up shows before the film ends"; "set back up the voice talking"). Swim: Dive.client holds the body at the water top, which made Roblox flip Swimming/Running/Freefall/GettingUp every ~0.5 s, so the walk animation played on the water. Now while held in water the land states (Running, RunningNoPhysics, Landed, GettingUp) are off and Swimming is put back; they come back when your feet find a floor in shallow water, climbing out, a seat, a cutscene, death. Intro: the film starts 1-13 s after leaving the Dock (crew gather + raft wait + card) but WakeBlink only waited ~1 s, so you woke before/during it. StoryService now sets player attribute `FilmDue` until 3 s after the film is sent; WakeBlink stays black while FilmDue or a cutscene runs and wakes on IntroDone. Talk page server was down: restarted (tools/talk/talk.cmd, http://127.0.0.1:8766). Tested: test place, in sea water state stays Swimming for 8 s with the swim clip (before: flips + walk clip), back on the spawn it is Running with the state enabled, no script errors. NOT tested: the intro fix in play (test place has no film), climbing out onto a raft by hand, wading onto a beach, phones, the real published game (needs a publish). **Next:** boss publishes dev (or says to), then a "Play our game" session.
**DONE 2026-12-14 (API session 11): stale task rows fixed** (a/tasks-status, on dev). Toy-look step 3 (common enemies) was already done (session 6); all of toy-look 1-6 is finished, do not redo. Checked the 5-day plan rows still marked "To do": Location markers, Dive, Few items + Next card, Coins and the 12-09 lobby row are all built (code named in each row of docs/tasks.md, now marked Done). Only open part: cutting Act I to 12 item kinds waits on the brothers ticking docs/cut-list.md. No code changed, no test needed. **Next:** the AI rows of the 5-day plan are done; per memory, publish waits on the boss (queue: Iggy, Big Yellow, Big Sal, Glowjaw, Old Toot, 4 bases). If nothing new comes from the boss, do a "Play our game" session (docs/playtest.md) and fix what it finds.
**DONE 2026-12-14 (API session 10): FPS segments 3+4** (a/fps-3, on dev). Toy-look 1-6 was already finished. Measured in the test place first (docs/perf.md, new section): terrain draws come from the water surface near the camera; the sea's size and the street paint change nothing, so the sea was NOT shrunk. SeaFloorView is now only 6.7 ms/s. Fix: DebrisService re-scanned the whole raft per floating piece per frame; now the raft edge is cached 1 s and the pieces move in one BulkMoveTo (22.7 -> ~9 ms/s server). Tested: test place Play, profiler before/after, 12 of 13 pieces drift, no script errors seen. NOT tested: hooking/netting a piece (that code path unchanged), a full crew, phones. **Next:** 5-day plan in docs/tasks.md: most open rows wait on brothers; next AI rows: Location markers / Coins / Few items + Next tracker (check each is not already built before starting).
**DONE 2026-12-14 (API session 9): toy-look step 6, trees** (a/pbr-kitpalms, on dev). Checked first: every tree already uses the real leafy PBR TreeLook (Config.TREE_USE: lobby, islets, streets, cutscene; CityView's PalmMesh is only the not-loaded fallback). The one left was the drowned-palm clump drifting at sea (SceneryKit KitPalms, an old Studio AI palm-tops mesh): it is now 3 TreeLook palms leaning out of the sea (Config.TREE_USE.Scenery, Config.SCENERY_PALMS; not loaded = old mesh). Tested: test place, SceneryKit.build+dressMeshes on the client gives Root + 3 Palm models, no script errors; picture `pictures` 2026-12-14/kitpalms-sea.jpg. NOT tested: a clump drifting past a moving raft (the test place spawns no drift), how deep they sit at the real SEA_Y, phones. Left as is: the raft PalmPot decor (a textured Studio AI prop, not a tree). **Next:** toy-look pass is finished (steps 1-6); pick the next item from the 5-day plan table in docs/tasks.md.
**DONE 2026-12-14 (API session 8): toy-look step 5, town Bld kit** (a/pbr-bldkit, on dev). Checked first: building walls already use MaterialVariants (BD_WhiteStucco / BD_WhiteSiding); Window, Tire, Driftwood are Studio AI meshes with their own textures; only the 5 Blender kit meshes (AC, Tank, Dish, Boarded, Laundry) were on the flat swatch atlas. `surfpbr.py -- BldKit <out>` re-UVs all 5 into one shared atlas and bakes it (painted metal with dents/rust, wood grain on boards and posts, cloth on the laundry; flipped faces gave 2 red normal squares, flattened). Uploaded to `SunnyBayUploads/pbr-misc/v3/ids.json` (5 models + 4 maps). Wired: Config.BUILDING_DRESS.Pbr, Looks/BldKit, `HeldPbr.DressKit()` (BoatService.Start spawns it) puts MeshParts in ReplicatedStorage.DressPbr; BuildingDressKit.take clones them, else the old SpecialMesh. Tested: test place, mesh sizes = old Native sizes, side-by-side looks right (`pictures` 2026-12-14/pbr-bldkit.jpg); Play: templates reach the client with the look, stand-in buildings get MeshPart pieces at the Config sizes, no script errors. NOT tested: the real town (test place has no buildings), night window lights near them, phones. **Next: toy-look step 6, trees** (TreeLook / Config tree meshes: check which still use a flat texture first).
**DONE 2026-12-14 (API session 7): toy-look step 4 checked + step 5 saucer** (a/pbr-saucer-crate, on dev). Step 4 bosses: nothing to do, all 8 (and every other BLENDER_MODELS creature) already have a full PBR Looks entry (colour + normal + roughness) applied by BlenderModels/BlenderSkin. Step 5 saucer: `art/blender/scripts/real/surfpbr.py` keeps saucer2's 21 pieces, sizes and pivots, re-UVs the 7 painted ones and bakes PBR (new `hull` recipe: riveted plate rings, sunken seams, per-plate shade, bevelled edges; the first bake had a near-flat normal map, redone). Uploaded (model 112700029461518, maps in `SunnyBayUploads/pbr-misc/v2/ids.json`, normal map was still "Reviewing"), wired: Config.BLENDER_MODELS.Saucer Surface + new `NoSurface` prefixes (Light/Beacon/Dome keep the old swatch texture; BlenderModels.luau), Looks/Saucer. Tested: test place Play, server template has all 21 pieces at the old sizes, 7 with the look; edit-mode before/after shot (`pictures` 2026-12-14/pbr-saucer.jpg); build OK. NOT tested: the saucer flying/spinning/legs/hatch in a real night raid, the mothership, phones. CrateMimic skipped: it is switched off in game (MIMIC_SKIN.Enabled = false; its v1 bake sits unused in pbr-misc/v1). **Next: toy-look step 5 rest, town Bld kit + props** (check which already use MaterialVariants first), then step 6 trees.
**DONE 2026-12-14 (API session 6): toy-look step 3, common enemies** (a/brute-real, on dev). Checked the list: Sargassum, Iguana, Anchor/Oar/Pipe, Alien, Neon, SoggyBody (and Bandit/Coral Coon, Gator, Deepling, Dog) already had real PBR looks (Shared.Looks SurfaceAppearances from the realism passes). Only the Brute Coon was still the old toy mesh: it now wears the real raccoon (same bones), scaled to its bigger box, darker coat (Looks/BruteCoon), Bandit clips. No upload. Tested: rojo build only. NOT tested: how it sits in the Brute's box in play (old toy rig stood on 2 legs; the old Blender brute was already on 4, so it should match), the clips' pace on the big one, phones. The held-items PBR pass (a/pbr-held) was already done and on dev. Talk page: tools/talk/talk.html has uncommitted edits in C:\drowned-world (big-face mode, voice pick, "over" word) from a talk session; left alone, not mine. **Next: toy-look step 4, bosses** (Diamond, BigSal, OldToot, Shellback, BigLid, Keeper, PuttPutt, Cartzilla): check which already have a Surface first, same as here.

**DONE 2026-12-14 13:35 (API session 5): talk page voice lock + live API money** (boss 13:00: "update api money correctly...
usb condenser mic, not so sensitive, say claude first, remember my voice, others need a code, turn red"). Money: new
`tools/apispend.py` is the one counter for the runner, the talk page and HQ: while a run works it writes a live estimate
(`api-live.json`), at the end the real cost replaces it; "left" is now always promo start minus spent (talk spend used to
leave it stale); stopped/crashed runs log their estimate instead of $0 (several 0.0 runs today were probably that). HQ and
the talk page re-read it every refresh. run-agent.py (untracked, his runner) now uses it too: takes effect next time he starts
the runner. Talk page: picks the USB condenser mic by itself (dropdown to change), loudness gate set from his voice at set-up
("Hears me: close/normal/far"), always listens but only acts on lines that start with "Claude" (tap the mic = no need),
"Claude, stop" stops work. First open shows set-up: choose a code, say 5 lines; his voice print keeps learning from clear
matches. A voice that doesn't match turns the face and page red with a padlock and asks for the code (typed, 10 min access,
5 wrong = 5 min wait); guests' messages reach me marked "not the boss". Typing works for 30 min after his voice was heard.
Tested: server lock/unlock/set-up/origin checks by hand; live money counter logged a stopped message's cost; page loads with
no script errors in Edge (picture of set-up below not taken for phone). NOT tested: everything with a real mic (headless Edge
can't open one here): his set-up, the voice match, the wake word, the USB pick, whether Edge listens on the USB mic or the
Windows default (if words come out wrong, make the USB mic the Windows default). The voice check is simple sound-shape +
pitch matching: it tells apart kids/women/most other voices; a very similar man's voice could pass, the code is the real
lock. **Next:** he does the set-up at the PC; then toy-look step 2 (raft/boats).

**DONE 2026-12-14 13:00 (API session 4): talk page** (boss 12:55: "a site with a yellow circle pixel face with reactions so I can talk to you verbally or text"). Double-click `tools/talk/talk.cmd` (or `python tools/talk/talk.py`, open http://127.0.0.1:8766 in Edge/Chrome). Tap the face, the mic or Space to talk; or type. The face listens, thinks, works (sweat drop + what it is doing), talks (mouth moves, reads the answer aloud), smiles when done, gets sleepy when idle. Same agent as run-agent.py (this repo, all tools), the chat carries on until "New chat"; Stop button; $5 cap per message, spend logged in api-spend.json. Only this PC can use it (127.0.0.1, other sites blocked). Tested: two real messages (reply + it remembered the first), page renders (picture `pictures` 2026-12-14/talk-page.jpg). NOT tested: the mic and spoken voice (need him at the PC), hands-free loop. **Next:** toy-look step 2 (raft/boats).

**DONE 2026-12-14 (API session 3): cooking pot look + Food Table** (a/cook-bench, merged 8b1d821 on dev). Iron cauldron on
3 feet over a log fire in a stone ring; embers glow always, flames + bubbles while cooking (Config.POT_LOOK). New Raft-tab
"Table" (Food Table, Plank 4 + Scrap 1, max 2/raft, Config.PREP_BENCH): cooked bowls go in a row (4 spots) on the nearest
table within 18 studs of the pot; full or no table = floor by the pot as before. Table made 11 studs long because 4 bowls
(2.04 wide) overlapped at 9. Picture: `pictures` 2026-12-14/cook-bench.jpg. Tested in the test place: table built on the
floor next to the pot, 5 stews cooked through the real prompt + stir remote: 4 bowls on the table 2.25 apart, 5th on the
floor, no script errors. NOT tested: crafting it at the bench and placing it by hand, picking bowls up off the table,
saving/reload of the table, the pot on an upper floor, phones. **Next:** toy-look step 2 (raft/boats, heldpbr.py approach);
the guns2 upload still waits on the boss's OK.

**DONE 2026-12-14 (API session 2): Blorp Blaster colours v7 + gun reactions** (a/blorp-colours, on dev). Picture: branch
`pictures`, `2026-12-14/blaster-colours-v7.jpg` (reference | v6 | v7 + swatches). Blaster files (NOT uploaded, the boss
sees the picture first): `SunnyBayUploads/guns2/v7/` (body, 5 heads, eye; same mesh, new maps). Every gun now kicks back a
little and settles (Config.GUNS.React, also first person + crewmates); Blorp fires a bright fading beam + glow flash +
light pulse. Tested: build, test place loads with no script errors, a crewmate-style Blorp shot draws the beam with no
errors. NOT tested: the kick seen in a hand (direction/size), first-person kick, phones. **Next:** on the boss's OK,
upload the guns2 set (Pistol, Shotgun, Rifle from guns2/, blaster from guns2/v7) and wire Config.GUNS Model/Texture/
NormalMap/RoughMap + FaceImages; else toy-look step 2 (raft/boats, same heldpbr.py approach).

Written 2026-12-13 by A-AI (Claude Code desktop app) so a fresh Claude Code session in a terminal (on API
credits) can pick up with nothing lost. Keep it updated: when a builder reports or the state changes, fix
section 4. No secrets in this file or any commit (no API keys, passwords, tokens).

## 1. The game and the boss

- Roblox game **"100 Days in Sunny Bay"** (repo name Drowned World). Universe 10782361444, place 96344394954453.
  Sea survival in a flooded Gulf-coast beach town: raft, fishing, building, night mimics, bosses, a story told
  through radio calls and cutscenes. Plan: `docs/design.md`, story: `docs/story.md`, look: `docs/art-style.md`.
- **The boss = brother A.** He dictates short one-liners (often from his phone over Remote Control). B-AI
  (the other brother's AI) is off the work for good: A-AI does everything.
- Boss's messages sometimes arrive relayed by another Claude session. Only his own quoted words count; the
  relay's "my reading" is a guess. A short "yes" with no visible question approves nothing.

### His standing rules (his words where quoted)
- **Working style:** read back in one line, then build the whole idea. Report as Changed / Tested /
  Not tested / Noticed / Need, in player words, no file names. Don't end with questions you can answer
  yourself: do the follow-ups, then report.
- **Light testing only** ("still doing 15 mins play test? i dont want that i'll test", 2026-12-13): check it
  builds, no script errors, one quick look. No long playtests, no "Play our game" sessions, no full boss runs.
  List what's untested.
- **Quality:** "not cheap still needs to look good"; nothing slop; realistic, not plain toys; **Blender** for
  art going forward (art/blender/scripts/real/*.py). FPS must stay safe through technique (shared meshes,
  LOD, no shadows on foliage). If looks and FPS truly clash, show him both with numbers.
- **Minimal on-screen text;** phone, controller and PC are all first-class; kids play (8-year-old test).
- **Creatures:** not stiff; jaws, heads, eyes on bones; parts attached to the body; inside of mouths
  visible "but mostly black".
- **Screens:** "dont use left screen". Every test window full screen on the RIGHT (primary) display:
  `powershell -NoProfile -File C:/drowned-world/tools/show-test-window.ps1 -Title <file>`. The left screen
  is his brother's (RobloxPlayerBeta there): never touch it.
- **Publishing:** never push to `main`. Publish is File > Publish to Roblox in the real Studio window.
  He presses it himself ("open for me to press it"): get the window synced and in front, tell him.
  Old standing rule (2026-12-11) was "publish without asking" for finished tested batches; on 2026-12-13 he
  chose to press it himself. Ask/tell before publishing.
- **Money/accounts:** never buy anything, never spend Robux, no cloud GPU rental without his OK on a price.
  ElevenLabs: only his signed-in account, ~10k credits, never buy credits, say the credit cost before
  generating. No sign-ups, no passwords typed, no CAPTCHAs, never chat, no friend requests/trades/groups.
- **Don't** approve permission cards or change permission settings; if a step is blocked, tell him.

## 2. Workflow

### Repo and branches
- Repo `C:/drowned-world` (GitHub jxyfxced/drowned-world). `dev` = the shared game (the main folder is on
  `dev`). `main` = the brothers' (never push). Work goes on `a/<name>` branches, merged into `dev`.
- Builders work in git worktrees under `C:/drowned-world/.claude/worktrees/` (Agent tool with
  isolation: worktree). They push `git push origin HEAD:dev HEAD:refs/heads/a/<name>` after merging origin/dev.
- After any push to dev, **sync the main folder** so Rojo serves it:
  `cd C:/drowned-world && git fetch -q origin && git merge -q --ff-only origin/dev`.
- Never commit: `.blend` files, `comic-board.jpg`, `fire-level5.jpg`, `new-monsters.jpg`, `test-boats.rbxlx`,
  the `drowned-world/` folder, test `.rbxlx` files. No `rm -rf`, no bare `git stash`.
- Commit trailer: `Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>` (use your own model's name).

### Rojo and the real Studio window
- Real place window title: **"100 Days in Sunny Bay - Roblox Studio"** (right screen).
- Open it if closed (the `roblox-studio:` protocol fails on this PC):
  `Start-Process "C:\Users\glory\AppData\Local\Roblox\Versions\<version>\RobloxStudioBeta.exe" -ArgumentList "-task","EditPlace","-placeId","96344394954453","-universeId","10782361444"`
  (find `<version>` with `Get-ChildItem C:\Users\glory\AppData\Local\Roblox\Versions -Filter RobloxStudioBeta.exe -Recurse`).
- Script sync: run `rojo serve default.project.json` from `C:/drowned-world` in the background (port 34872).
  The boss presses **Connect** in the Rojo plugin in that window. Check it's linked:
  `Get-NetTCPConnection -LocalPort 34872 -State Established`.
- In the real window: **never play, stop, edit, run execute_luau, or close it** (it's his play window).
  Only uploads through Studio MCP `open_cloud_invoke` (creator 108805097), and only when he isn't playing.
- No scripts are ever edited inside Studio: code comes from git through Rojo.

### Test windows (local test place)
- In a worktree: `rojo build tools/test.project.json -o test-x.rbxlx`, open it with RobloxStudioBeta.exe
  (double-click on .rbxlx says "Application not found"), then show-test-window.ps1 -Title test-x.
- **One test window at a time. Free memory above 2 GB first:**
  `(Get-CimInstance Win32_OperatingSystem).FreePhysicalMemory/1MB`. One Blender bake at a time.
- Close only your own window by its title, delete the file. Never close programs you didn't start.
- In Play: `workspace:SetAttribute("TestNoDeath", true)` on the server keeps you alive. Debug hooks exist
  per boss (e.g. `OldTootDebug`, `RaiderNestDebug` BindableFunctions).

### Builders (subagents)
- Start each with the Agent tool, `isolation: "worktree"`, `run_in_background: true`, a short name, and a
  brief that has: start command (`git fetch origin && git checkout -B a/<name> origin/dev`), the boss's exact
  words, what to read, what to build, the lessons below, testing rules (right screen, memory, one window),
  upload rules, the push command, the rules list, and the report format. Old briefs for copying:
  `docs/briefs/brief12.txt` (Old Toot remake, the model brief) and `docs/briefs/brief11.txt`.
- When a builder reports: sync the main folder, check the build (`rojo build default.project.json -o x.rbxlx`),
  send the boss the pictures (SendUserFile), report in his format.

### Art pipeline (Blender -> Roblox)
- Scripts `art/blender/scripts/real/*.py` (biglid, bigyellow, bigsal, glowjaw, oldtoot, diamond...),
  `ranim.py` (animation clips; Roblox bones have Blender's Z flipped, ranim fixes it), `rmouth.py` (matte
  near-black mouths). Bake colour/normal/roughness, export FBX into
  `C:\Users\glory\Documents\SunnyBayUploads\real6\v2\`.
- Upload FBX (Model), maps (Image), clips (.rbxmx as contentType "model/x-rbxm") via open_cloud_invoke.
  Wire ids in `Config.BLENDER_MODELS` (+ `src/shared/Looks/<Name>.model.json` for the maps). Keep the old
  look as a fallback (SkinOnly pattern). Log ids in `C:\Users\glory\Documents\SunnyBayUploads\pending.txt`
  and `docs/assets.md`.
- Lessons: Roblox drops bones with no skin; don't put a body roll in clips when the server rolls the creature;
  stream models Atomic and wait on the client; check the mouth inside after baking; check 0 unweighted
  vertices; a clip named "Tell" is turned into Roar by BlenderSkin.Play; texture uploads hit 429 rate limits
  (wait and retry).

### Pictures branch
- Orphan branch `pictures` holds before/after shots (creatures-v2/, npc-bases/, old-toot/, diamonds/, opening/):
  `git worktree add --detach <tmp> origin/pictures`, copy JPGs resized to 1024 (quality 82), commit,
  `git push origin HEAD:refs/heads/pictures`, `git worktree remove --force <tmp>`.

### Docs to keep updated
- `docs/whats-new.md` ("Done (simple words)" line on top for every finished task), `docs/decisions.md`
  (one line per design call), `docs/lessons.md`, `docs/assets.md`, `docs/tasks.md`, this file.

## 3. Where things are
- Code: `src/server/Services/*` (one module per system, Init/Start), `src/client/*`, `src/shared/Config.luau`
  (all tunables), `src/shared/Looks/`.
- Tools: `tools/show-test-window.ps1`, `tools/test.project.json`, `tools/test-place.ps1`, `tools/perf-measure.luau`.
- Research: `docs/research/` (study-swimming.md, study-voice-sfx.md, hands-on notes).
- PC folders: uploads `C:\Users\glory\Documents\SunnyBayUploads\` (pending.txt = upload ledger),
  voice takes `C:\Users\glory\Documents\SunnyBayVoices\test\`, memory
  `C:\Users\glory\.claude\projects\C--drowned-world\memory\` (A-AI's saved rules; the terminal session sees
  them too if run from `C:\drowned-world`).

## 4. State on 2026-12-14, held-items PBR uploaded + wired (update this)

**Boats PBR wired (toy-look step 2, a/pbr-boats, on dev 2026-12-14):** `art/blender/scripts/real/boatpbr.py` (imports heldpbr.py helpers) bakes Dinghy, JetSki, Airboat into `SunnyBayUploads/pbr-boats/v1/` (FBX + 4 maps + boatpbr.json); uploaded (ids.json, docs/assets.md); `python tools/boatpbr-wire.py` writes Config.BOAT_PBR + Shared.Looks.Boat<Kind>. Server `HeldPbr.Boat(kind)` loads each once (BoatService.Start preloads); BoatService.build uses `HeldPbr.BoatReady` (no yield): the PBR mesh sits at Offset, part boat goes invisible (still the collision), Airboat seats move to its benches/chair; not loaded = the older looks. Raft floor was already PBR (Config.LOOK_WOOD_VARIANT RaftPlanks MaterialVariant), not redone. Tested: test place, all 3 load with maps, no script errors, before/after `pictures/2026-12-14/pbr-boats-sidebyside.jpg`. NOT tested: driving/riding (seat spots on the new Airboat, JetSki mesh handlebar vs the HelmLook handlebar may double up), propeller spot vs new meshes up close, phones. **Next: toy-look step 3, common enemies.**

**Held items PBR wired (a/pbr-held-wire, on dev):** 14 FBX + 55 maps uploaded (ids: `SunnyBayUploads/pbr-held/v1/ids.json`, docs/assets.md). Server module `HeldPbr` loads Config.HELD_PBR[name].Model and puts Shared.Looks.Held<Name> (SurfaceAppearance) on it; used first by GearService (weapons + axe), ToolLookService (rod/sack/jacket/armor), GunService (Harpoon, Nail Gun) and DebrisService (net); old looks stay as the fallback. Re-wire after new uploads: `python tools/heldpbr-wire.py`. Tested: test place, all 14 load on the server with their maps, in-Studio line-up shot looks right. NOT tested: held in a hand in play (grip points/turns of the new meshes), the worn jacket/armor/sack on a body, Harpoon/Nail Gun muzzle vs new mesh, phones. Known weak looks from the bake (not redone, boss said upload all): BigSack smooth clay, BarnacleArmor patchwork, Machete blade dark, ButterKnife faceted. **Next: toy-look step 2, raft/boats** (same heldpbr.py approach), then common enemies.


**(Answered: upload all 14; done.) Old question (held items PBR, step 1 of the toy-look pass):** the before/after sheet is ready: `SunnyBayUploads/pbr-held/sidebyside.jpg` (also on GitHub, branch `pictures`, `pbr-held/sidebyside.jpg`). OK to upload and wire these 14 (Axe, BarnacleArmor, BigSack, BoatHook, ButterKnife, Crowbar, FishingRod, HarpoonGun, LifeJacket, Machete, NailGun, Net, SalsWrench, Spear), then go on to step 2 (raft/boats)? Or redo some first?

**Held items PBR (done 2026-12-14 on API, 9078d33 on dev; scripts only, nothing uploaded or wired):** `art/blender/scripts/real/heldpbr.py` bakes all 14 held items (~90 s each, ~20 min total) into `SunnyBayUploads/pbr-held/v1/`: `<Name>.fbx` + `_Color/_Normal/_Rough/_Metal.png` (1024 + `_512` copies) + `heldpbr.json` (tris 700-4000, size, centre = Offset). `heldpreview.py` renders a full shot + close-up per item into `pbr-held/renders/`. The "before" shots are Studio captures of today's in-game meshes. What I saw myself: steel, wood grain, tape, fabric weave, chipped paint and rounded edges really show; weaker: BigSack still looks like smooth clay (the rope ties look like sticks), Barnacle Armor keeps the same patchwork colours, the Machete blade comes out nearly black, the ButterKnife blade looks faceted up close. Next when he says go: upload FBX + maps (open_cloud_invoke, creator 108805097, wait out 429s), wire them with a SurfaceAppearance (Config.TOOL_MODELS / GEAR_WEAPONS + the Gun model entries; Offset from heldpbr.json), keep the old look as the fallback, log ids in pending.txt and docs/assets.md, build check. Axe, Net and NailGun get a mesh for the first time (they are plain parts now). Trailer clips wait on the boss pasting the A-R plan (it is not in this repo).

**Switch to API (boss, 2026-12-14 ~15:00 UTC: "yes switch"):** the desktop session stopped at weekly ~97%. Work continues in a terminal Claude Code on his API credits (§6). Nothing in flight: no builders running, dev clean at b3e9e5e, Rojo linked, dashboard on :8765. Next up on API: trailer clips (see below), then the texture pass; blaster faces still wait on his pick.

**Usage:** weekly 95% at 10:31 UTC (resets 2026-12-18 21:00 UTC). Boss: don't hit 100% before the game is playable; stop with a buffer (~98%), leave the big texture pass for after the reset. Work in small pushed pieces; prefer no-model work (Blender scripts, Flow on the Pro account).

**Landed on dev since 08:55 (build-checked only, nothing play-tested):** raft upper-floor saves; real tool models (rod, sack, jacket, armor) uploaded and wired; scarier, quicker monsters (fall ragdoll removed, fall damage, crouch/dash, scary poses); 6 update bosses uploaded (`UPDATE_BOSSES.Enabled` still false, no animation clips); boost/underwater boost meter UI; brighter but scary nights (`LOOK_KEYS` night rows, `NIGHT_MOOD` far sounds + horizon lightning, `CUTSCENE_NIGHT_BOOST`); underwater see-up (`UNDERWATER`); settings dim fix + device close hint on every menu (`UiTheme.CloseHint`, B / Backspace / tap X); thumbnails v3 (docs/thumbnails/v3, not set on Roblox); gun counter at Sunny Bay Outdoors (Pistol 50, Shotgun 110, Rifle 180) + Blorp Blaster at saucer crash pods (block look until models upload).

**Since 10:15 (on dev, build-checked only):** guns-3 4b41439: water splash per gun, own fire/hit sounds (Config.AUDIO_SFX Gun*/Hit*), ammo looks (Config.GUNS.AmmoLook) + ammo boxes on the gun counter. Overmind voice page DELETED by the boss (11:25; tools/face removed, in git history if ever wanted). Rule: at 99% weekly move to his API credits (§6).

**Done 11:40 (fixes-1, 1c927b6):** map names no longer overlap (Config.MINIMAP.NameNudge); aid shed on the roof next to Big Sal's lair (Config.AFTERMATH.Aid.NextToLair); tame dogs stand on drawn roofs (Config.SOLID.TownGround). Build only.

**Done 16:25-16:42 UTC (runner):** all 14 held items uploaded + wired with real textures (HeldPbr); Blorp Blaster v7 colours + recoil + ray beam for all guns. pbr-held's "credit" failure is resolved by that.

**Done ~14:40:** first-day grace (336ac6d, Config.FIRST_DAY_GRACE 120 s: fresh crews get no night threats for their first 2 min at sea); axe breaks boards/windows/doors (6d9bbcf, Config.CHOP.BreakHits/BreakLoot, BREAK_IN.ReopenSeconds 300; street trees still not choppable). Build only.

**Trailer clips (boss 14:29, 18 clips A-R; plan lives in the claude.ai project files, not in this repo):** NOT started for real. Try 1 (clip C) failed: the test place opens on the Dock PLAY menu which takes the screen back, and the camera fogs out white. The Studio MCP recorder gives 1536x848 at ~29 fps, not the plan's 1080p60. Needs: press PLAY / sail first, then hide GUI; use the boss's own screen recorder (OBS/Xbox Game Bar) on the test window for 1080p60, or accept 848p. Water Cannon (clip P) was removed from the game; K/N/O: boss 14:30 "use an ai or npc like a smart in game npc for what you need players for" -> scripted stand-in players (player-looking avatars, emotes, boat driving), recording-only (test place or a dev flag, never in the live game); drop any shot that looks fake. Do on API credits or after the 12-18 reset.

**In progress:**
- **(DONE v7, see top) Blorp Blaster colours only** (boss 16:21 UTC, looking at pictures/2026-12-14/guns-blaster-v6.jpg: "The gun is OK it's just the texture like in color. Remember when I told you about that."). KEEP the v6 mesh and shape (no reshaping or re-sculpting). Redo only the texture colours to match his reference (`SunnyBayUploads/guns2/flow-banana3/`, Alien_expression_sheet + fc03c74e): body/skin, face, eyes (iris), goo. Judge under Roblox lighting in a test place, not only in Blender. Push a side-by-side with colour swatches (reference vs in-game) to branch `pictures` + INDEX.md line.
  - **Same job, gun reactions** (boss 16:21: "not completely change of color... gun reactions as well, rather than just the faces... how it's getting pushed back... not too hard... shoot like a ray gun"): colours: boss 16:34 "you can do like a full recolor": a full recolour is allowed if it looks better (matching the reference is still the safe start). Keep the face animations and add: light recoil (kicks back a little, settles, never hard), ray-gun firing (muzzle glow/charge, bright bolt or beam, small flash, soft pulse through the body/goo, ray-gun sound if missing). Same idea for the other guns, scaled to each, if not risky; cheap on phones (Config.GUNS). Before/after picture or clip frames to `pictures` + INDEX.md.
- **DONE (8b1d821 on dev): cooking pot + Food Table.** Was: **NEXT after the Blorp Blaster job: cooking pot + prep bench** (boss 16:43 UTC: "a better cooking pot that, like, just visually... you put the food on the table afterwards... instead of it popping up on the floor... a table that you have to add next to it... something like a bench. It needs to make sense."). (1) Pot: visual upgrade only (real-looking pot, steam, bubbling top, soft fire glow; cheap on phones; cooking rules unchanged). (2) New placeable prep bench/counter (driftwood or scrap planks on crates, fits the flooded town), built in the Raft tab like other deck items, one floor tile, sensible recipe (e.g. Plank + Scrap; tell the boss). (3) Cooked food is set down in neat spots on a bench next to the pot (sitting on top, not floating or stacked inside each other); with no bench nearby, food goes where it does now. Picture to `pictures` + INDEX.md.
- Blaster faces: PAUSED until the boss picks a new way to make them (v6 still doesn't match his reference).
- guns-2 (branch a/guns-2): v2 gun meshes + Blorp Blaster rebuilt from the Nano Banana 3 faces in `SunnyBayUploads/guns2/flow-banana3/` (faces only, NO neck: boss rule). Full PBR maps + mood-reactive maps. Resume notes: `art/blender/scripts/real/GUNS2_RESUME.md`. Nothing uploaded; boss sees the old/new side-by-side first. Boss rules for the blaster: match the reference faces exactly (not 'cuter'), real geometry, separate rigged eyeballs, lumpy skin, NO painted/projected shading (flat-light test), no neck. Hand grip on handle + trigger in 1st AND 3rd person (done, untested in Studio). Never texture avatar hands. Face page 'Bloop': tools/face (python -m http.server 8766), reply brain is a stub.
- Game-wide "toy look" PBR pass (boss: "just a color drawn on a 3D model"). Order: 1) held items only (NEVER texture hands/arms: they are the player's own Roblox avatar), 2) raft/boats, 3) common enemies (Sargassum, Iguana, Anchor/Oar/Pipe, BruteCoon, Alien, Neon, SoggyBody), 4) bosses (Diamond, BigSal, OldToot, Shellback, BigLid, Keeper, PuttPutt, Cartzilla), 5) town Bld kit + props, saucer, CrateMimic, 6) trees. Show a before/after of #1 before rolling out. Paused for usage.

**Flow rule:** Google Flow on the boss's Pro account (Hurley Fragnet); check Nano Banana 3 is the image default (Agent settings → Image defaults) before every picture; never 2.1.

<details><summary>Older state (08:55)</summary>

State on 2026-12-14 ~08:55 UTC
Later on 2026-12-14 (all on dev, build-checked only, nothing play-tested by AI; boss tests himself):
- Play-test fixes: gull brings real fish (less text), crew-jobs force-field ring, diamond icon v2 (uploaded 128269184923152, wired),
  class back tools off + no player knockback, jet ski handlebar + fists, held-item grips (HeldItem/HeldPose).
- Raft tab = Floor, Stairs, Wood Wall, Metal Wall, Rain Catcher, Grill, Crab Trap, Lantern, Potted Palm, Deck Pump Hose,
  Flare Launcher (+Rope material). 3 levels max (Config.RAFT_LEVELS.Max). Campfire MACHINES sign + build prompts removed.
  Gap: upper floors are not saved on rejoin.
- Tools tab = Fishing Rod, Axe, Spear, Crowbar, Big Sack, Life Jacket. Captain Lou "Gear" tab sells Harpoon 60, Nail Gun 35,
  Armor 90. Water Cannon removed (old saves -> Deck Pump Hose). Harpoon = band speargun on a rope that reels in.
- Harpoon gun model 88360469695477 + tex 111694813011247 wired (GunService meshOf, parts fallback).
- Deck Pump / Flare Launcher models uploaded and wired via Config.DECK_DEFENSE.*.Model (InsertService).
- Glowjaw scales per night (Config.NIGHT_HUNTER.Scale): night 1 = 18 hp, flees at 35% once; tail wave n20+, helpers n50+.
- Intro film plays on every join (Config.CUTSCENE_INTRO_EVERY_JOIN).
- Binoculars fixed (raise, shift-lock look, glint for others; Config.BINO).
- Still waiting on boss: 6 update-boss model uploads, fall ragdoll keep/remove, thumbnail kids remake, 3D textures game-wide,
  ElevenLabs batch. Usage at 08:34: weekly 89%.

### Earlier state (~06:00 UTC)
- **On dev (C:/drowned-world fast-forwarded; rojo serve task syncs it into the real window when the boss presses
  Connect):** everything listed for 2026-12-13 plus: map shapes v2 (a/map-shapes-2: spotted = plain grey, found =
  own colour), Mom's radio voice chain + recorded take 1 (Config.CINEMA.Voice.mom_radio 124537129014621, was still
  in moderation), story board v2 photos (4 approved ids in Config.STORY_BOARD), NPC feet on real ground
  (a/npc-ground 2bab827: SolidService.Feet/StandOn/KeepStanding + server WorldModel copy of the client-drawn town),
  Big Sal's dry rooftop lair at Seashell Apartments + Belly Charge (a/bigsal-lair 57b7697; no entrance cutscene,
  the boss said "not entrance scene").
- **Published?** Not since 2026-12-12. Only on the boss's word; he presses Publish himself.
- **Real Studio window:** "100 Days in Sunny Bay" open (A-AI reopened it 2026-12-14 ~05:35 UTC for uploads).
  Open Cloud uploads ONLY work from that window (test windows lack asset scopes). Never play/edit/close it.
- **Builders running (in-session subagents; if this session died, redo from these branches):**
  1. origins-1, branch a/boss-origins: every boss intro cut to ~half, other half = a real acted origin cinematic
     (3-5 shots, camera moves, creature changing on screen, no text cards, eerie not gory; may grow up to +30%).
     12 bosses in order: Big Sal, Iggy Rex, Big Yellow, Old Toot, Fin, Big Lid, Neon, Glowjaw, Shellback,
     Big Mardi, Scorchbill, Specimen X. Pushed to dev boss by boss; check docs/story.md for which are done.
  2. newbosses-1, branch a/new-bosses: 6 NEW bosses held for a later update behind Config.UPDATE_BOSSES.Enabled
     = false (Studio test: workspace attribute UpdateBosses): Gulp (water-park gator), Pelly (Shrimp Docks
     pelican), Putt-Putt (Mini Golf snapping turtle with the windmill), Big Red (fire-station octopus), Cartzilla
     (SuperMart cart mimic), The Keeper (lighthouse keeper Walt, turns back). Each with lair, moving fight, origin
     cinematic. "3D textures": sculpt-baked normal + colour + roughness (+metal) SurfaceAppearance, 1024 max;
     ONLY on these new bosses until the boss sees the Gulp sample (smooth vs 3D pictures) and says yes to the
     whole game. Uploads queued in C:/Users/glory/Documents/SunnyBayUploads/newbosses/ + pending.txt.
- **The boss's current orders (2026-12-14):** finish this whole batch TODAY; skip game testing (build + no script
  errors only; he tests when he plays; list what's untested); work fast but don't hit 100% weekly before finishing;
  keep this handover current so a terminal session on API credits can resume (no keys in files).
- **Usage at 06:00 UTC:** weekly 86% (resets 2026-12-18 21:00 UTC), 5-hour 10%.
- **Waiting on the boss:** ElevenLabs ~3,700-credit voice batch (he picked Mom take 1; the rest waits for his
  word); revive rules; grappling harpoon; crew kick / night glow; "12 to 13 places" + raft item wording;
  whether 3D textures go game-wide (after the Gulp sample).
- **Small follow-ups noticed:** tamed/moving dogs still can't walk on drawn roofs (extend SolidService ghost to
  GroundY/Step); Big Sal has no walk/charge clip (charge reuses stomp); Sal's aid shed still at its old spot;
  map pier/apartments labels overlap; story photo of Mom's boat people look toy-like.
- **Not tested anywhere:** real phones, 2+ real players, real saves, controllers on new UI, and nothing from
  2026-12-14 was play-tested (by the boss's order).


</details>

### Standing rules (boss, 2026-12-14)
- **No unneeded windows or apps.** Close everything you or a builder opened (test Studio windows, headless/extra Edge or Chrome, screenshot helpers, extra terminals, idle Blender, stray servers) as soon as its job is done. Keep open only: the dashboard window (LEFT screen), the dashboard server, Rojo, and what an active job needs right now (one Blender job at a time). Never close the boss's own apps or his Studio window. The project is just the boss and A-AI now.
- **Hourly tidy:** `tools/tidy/tidy.ps1 -Loop` (no AI) puts the dashboard left, reopens it if closed, closes "mighty" pop-ups, headless Edge and test-* Studio windows, and lists everything else in tools/tidy/last.txt.
- **Pictures to his phone (boss 16:15):** every picture for the boss also goes on branch `pictures` (never merged): `YYYY-MM-DD/name.jpg`, jpg ≤1600 px wide, plus a line at the top of `INDEX.md` (file · what · time UTC). Temporary worktree of origin/pictures, push, remove it. Me, run-agent.py and every builder.
- **High quality pictures.** Pages render at full native resolution (canvas x devicePixelRatio, crisp lines, no blur smear). Screenshots are sent at full resolution, never scaled down.

### While you slept (2026-12-14, from ~10:35 UTC)
- Blaster face redo v5 done (0561645, shots/guns2-sidebyside.jpg): nothing painted, real eyeballs, teeth and tongue, but it does NOT match the reference yet (head is still a plain ball, no nose/cheeks, eyes are flat discs, faceted). Bullets per gun are in (tracers and casings, shotgun pellets and smoke, green goo blob); still missing: water splash, each gun's own sound, ammo looks. Next: a new head shape built from the reference, waiting on the boss's pick.
- Rule: stop around 98% weekly. Nothing published, nothing uploaded.

## 5. Known problems and lessons
- Network drops (ENOTFOUND) stop builders: resume them with SendMessage.
- The real Studio window may close; builders then queue uploads. Reopen it as in section 2.
- Graphics/driver crashes and low memory kill test windows: keep one window, check memory first.
- Computer-use permission cards can only be approved in the desktop app on the PC, not over Remote Control,
  and not while background work runs. Ask the boss to press things himself instead (Rojo Connect, Publish).
- vidIQ credits are almost empty; fandom wikis block automated fetches.
- `Config.AUDIO_SFX.BossRoar` is listed twice (the later wins); harmless, can be cleaned.
- Terrain water top is at Y 0 (terrain snaps to 4-stud cells), not RAFT_DECK_Y + WATER_SURFACE_OFFSET.
- Scheduled-task creation was denied once: don't work around it.

## 6. How to resume in a terminal on API credits
**When:** the boss's rule (2026-12-14): once weekly usage reaches 99%, the work moves to the API on his own credits. He makes the key and sets a monthly spend limit in the Console himself; no key in any file or the repo.
Boss's own steps (nobody else should handle the key):
1. Get an Anthropic API key from console.anthropic.com (his account, add billing there).
2. In PowerShell: `setx ANTHROPIC_API_KEY "<his key>"`, open a new terminal.
   (Or run `claude` and choose to log in with the API key / Console account when asked.)
3. `cd C:\drowned-world` then `claude`.
4. First prompt: "Read CLAUDE.md and docs/handover.md, then carry on."
5. For Studio tools: the Roblox Studio MCP and Blender MCP must be added to that Claude Code
   (`claude mcp list` shows what's there; add them the same way they're set up in the desktop app's settings).

The new session's first steps:
1. `git -C C:/drowned-world fetch origin` and `git -C C:/drowned-world status` (main folder on dev).
2. `git branch -r` and check the four builder branches in section 4: merge finished ones (after a build check),
   continue unfinished ones in a worktree.
3. Start Rojo: `rojo serve default.project.json` in C:/drowned-world (background); ask the boss to press
   Connect; check with `Get-NetTCPConnection -LocalPort 34872 -State Established`.
4. Read the memory folder (section 3) for anything newer than this file.
5. Ask the boss the open questions in section 4 that still matter, then build.
6. Restart the helpers this desktop session ran in the background (they stop when it ends), from C:/drowned-world:
   `python tools/dashboard/dashboard.py` (:8765) and `powershell -NoProfile -File tools/tidy/tidy.ps1 -Loop -Minutes 60` (dashboard LEFT).
- 2026-12-14 done: guns2 v7 uploaded (40 assets, ids SunnyBayUploads/guns2/v7/ids.txt) + wired (Config.GUNS Model/maps, Blorp Heads+Eye; GunService dressBlasterHeads; AlienBlasterFace mood heads/eyes), dev 242e868, picture pictures/2026-12-14/guns2-uploaded.jpg. NOT tested in Studio (only 1.4 GB free RAM). Next: Studio play check of guns in hand (heads swap, eyes, grip) when RAM allows.
- 2026-12-14 done: toy-look step 3 (and 4-6) found already done, no work needed (all enemy/boss/kit/tree Looks have PBR maps; decisions.md:908). Next: guns2 in-hand Studio check (a/guns2-check, another runner is on it); after that only boss-waiting rows.
- 2026-12-14 15:23 checked: toy-look step 3 already done (no redo); guns2 in-hand check is live in another runner (C:\drowned-world-work, a/guns2-check, test-cut open 15:19), not touched. Next: let that runner finish guns2-check; then only boss-waiting rows.
- 2026-12-14 15:24 run5: guns2-check still live in another runner (a/guns2-check, started 15:19); not duplicated. Next: when a/guns2-check is on dev, only boss-waiting rows remain.
