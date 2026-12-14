# Guns 2 art: resume notes (A-AI builder, branch a/guns-2)
Rerun (one blender.exe at a time; check `tasklist | grep -i blender` first):
`"C:/Program Files/Blender Foundation/Blender 5.3/blender.exe" -b --factory-startup --python art/blender/scripts/real/guns2.py -- C:/Users/glory/Documents/SunnyBayUploads/guns2 <scratchpad>/shots/guns2-preview.jpg <scratchpad>/shots/guns2-face.jpg`
Nothing is uploaded; uploads wait for the boss.

- (a) DONE 2026-12-14: real-gun colours go in linear (true gunmetal, darker wood), wear only on sharp bevels, gunmetal pistol hood. Gun files copied to SunnyBayUploads/guns2.
- (b) NEXT: crop flow-banana3/Alien_skin_and_shell_textures_7156990a.jpg halves -> guns2/flow/Skin.png, Shell.png (square, tileable); rerun.
- (c) then: sculpted heads per the sheet flow-banana3/Alien_expression_sheet_faces_5ef72d8f.jpg, NO neck (head sits on the gun, normal grip in alien skin); shots/guns2-sidebyside.jpg (OLD left, NEW right).
- (d) then: reactive maps (Mad creases, Yawn smooth, Panic sweat + flush, vent pulse, blink wetness) + Luau head swap per mood.
- (b) DONE: guns2/flow/Skin.png + Shell.png cropped (centre 992 px of each half of Alien_skin_and_shell_textures_7156990a.jpg, cross-faded tileable, 1024).
- (c) IN PROGRESS: no neck (head on the gun body, raked skin pistol grip); sheet faces projected onto sculpted heads (v3). Next: real depth (separate eyeballs in deep sockets, nostril holes, deep mouth), raking side shot, shots/guns2-sidebyside.jpg.
- (e) started: Config HandAt/OffHandAt + HeldItem opts.HandAt (Luau); Blender "Grip"/"OffHand" empties -> guns2.json grip_/offhand_roblox_xyz.
- (c) DONE: v4 heads with real depth (separate eyeballs in deep sockets, lid rims, brow ridge, nostril holes, deep mouth), raking side shots; shots/guns2-sidebyside.jpg.
- (e) DONE (code, untested in Studio): Config HandAt/OffHandAt per gun from guns2.json; MeshOffsets refreshed; GunLook blaster part look has no neck (raked grip, head on top).
- NEXT (d): reactive maps + Luau head-mesh swap per mood (heads uploaded later), overheat flush/sweat, vent pulse; then Studio check of the hand points.
- (c) REDO 2026-12-14: no picture projection; procedural skin colour, Banana Skin/Shell as height relief, no AO/painted shading in any colour map; separate rigged eyeball mesh AlienBlaster_Eye (iris/pupil geometry; per-mood eye_at in guns2.json); modelled teeth + tongue. Face panels 1920x1080 (flat + raking). Still short of the reference: nose/cheeks weak, faceted triangles from the 3200-tri decimation.
- Bullets piece 1 DONE (code): Config.GUNS.ShotFx + Gun.client casings/smoke/trails/goo wobble/splats. Not done: water splash, own sounds, ammo pickups/magazines look.
- v6 2026-12-14: reference-sampled colours (skin 124,184,174; iris 50,96,96; sclera 220,224,221; mouth 105,56,56; tongue 187,114,110; teeth 222,215,205; tips 250,190,135), Standard view transform, nose/cheek/chin bumps, 7000-tri heads, domed iris/pupil, Roblox-light shot (shots/guns2-roblox.jpg). Compose: scratchpad tools/compose6.py <shots> <guns2 dir>. Open: facet patches, head still too round vs the gumdrop reference.
