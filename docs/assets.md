# Outside assets in the game

Every Creator Store model/audio/image the AIs use, after the safety check in CLAUDE.md. Studio AI-generated
assets don't need a line unless they are uploaded as their own asset.

| Asset id | Name | Creator | Type | Used where | Checked (scripts removed) |
|---|---|---|---|---|---|
| Mesh 102493152761593, texture 77693966411615 | Shellback body (Studio AI `generate_mesh`, 5000 tris; prompt "Wide flat oval crab torso … three short jointed walking legs on each side, wide smiling mouth line … no pincers, no eyes … stylized chunky toy style, flat bright colors") | Studio AI (this account) | Mesh | `Map.Act1.Stadium.Stadium.Shellback.CrabBody` | No scripts (generated) |
| Mesh 83704386066872, texture 74814875335810 | Shellback big claw (Studio AI `generate_mesh`, explicit parts, kept only "big claw"; prompt "Cartoon crab with one very large open pincer claw raised up, chunky toy style, bright orange-red with cream inner edges") | Studio AI (this account) | Mesh | `Map.Act1.Stadium.Stadium.Arms.Arm2.ClawMesh` | No scripts (generated) |
