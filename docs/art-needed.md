# Art needed

Placeholders in the game that need real art. Owner of art: brother B / art.
Add a line when you add a placeholder; tick it off when the art is in.

| What | Where it's used | Placeholder now | Notes |
|---|---|---|---|
| Health icon | Survival bars, middle-left HUD (`src/client/SurvivalBars.client.luau`) | Text "HEALTH" | Square, readable at 24 px |
| Hunger icon | Survival bars | Text "HUNGER" | Square, readable at 24 px |
| Thirst icon | Survival bars | Text "THIRST" | Square, readable at 24 px |
| Bar frame + fill textures | Survival bars (220 × 28 px each) | Flat colour bars, rounded corners | 9-slice friendly; red / orange / blue fills |
| Crew panel | Key P, right side (`src/client/CrewPanel.client.luau`) | Dark rounded box, text rows, blue buttons | Leader badge (now "★"); invite pop-up; matches the 4 crew portraits on the left (design.md §8) |
| Raft pieces (core, foundation) | `RaftService` pieces, 4 × 1 × 4 studs | Plain parts, WoodPlanks material, two browns | Core must look different (design.md §5); damaged look at low health would help |
| Build-mode ghost + hint | Key B (`src/client/RaftBuild.client.luau`) | See-through box, text hint | Green = can place, red = can't |
