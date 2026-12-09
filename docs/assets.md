# Outside assets in the game

Every Creator Store model/audio/image the AIs use, after the safety check in CLAUDE.md. Studio AI-generated
assets don't need a line unless they are uploaded as their own asset.

| Asset id | Name | Creator | Type | Used where | Checked (scripts removed) |
|---|---|---|---|---|---|
| Mesh 102493152761593, texture 77693966411615 | Shellback body (Studio AI `generate_mesh`, 5000 tris; prompt "Wide flat oval crab torso … three short jointed walking legs on each side, wide smiling mouth line … no pincers, no eyes … stylized chunky toy style, flat bright colors") | Studio AI (this account) | Mesh | `Map.Act1.Stadium.Stadium.Shellback.CrabBody` | No scripts (generated) |
| Mesh 83704386066872, texture 74814875335810 | Shellback big claw (Studio AI `generate_mesh`, explicit parts, kept only "big claw"; prompt "Cartoon crab with one very large open pincer claw raised up, chunky toy style, bright orange-red with cream inner edges") | Studio AI (this account) | Mesh | `Map.Act1.Stadium.Stadium.Arms.Arm2.ClawMesh` | No scripts (generated) |
| Mesh 97450977441570, texture 121218641782320 | Fin the shark (Studio AI `generate_mesh`, 5000 tris, no segmentation; prompt "Long cartoon great white shark, body three times longer than tall, pointed snout, tall triangle dorsal fin … steel blue back and cream white belly, smooth stylized toy style, flat bright colors, swimming straight"); scaled ×1.4 | Studio AI (this account) | Mesh | `Map.Act1.Suburbs.FinPool.Fin.SharkMesh` | No scripts (generated) |
| Mesh 116024791697329 (base) + 88927053940176 (lid), textures 97277449811553 / 117724831486116 | Big Lid's chest (Studio AI `generate_mesh`, 4000 tris, explicit parts "chest base", "chest lid"; prompt "Cartoon pirate treasure chest, wide box shape (wider than tall), red-brown wooden planks with shiny gold metal bands and gold corner caps, curved rounded lid, bright and friendly game style, lid closed"); base stretched to 12.4×7.2×9.3, lid to 12.4×4×9.4 | Studio AI (this account) | Mesh | `Map.Act1.Wreck.LuckyGull.BigLid.ChestMesh`, `BigLid.Lid.LidMesh` | No scripts (generated) |
