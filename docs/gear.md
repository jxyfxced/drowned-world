# Gear: weapons, armor, food, machines (A-AI 2026-12-09)

Brother A: "add starter weapon, all weapons and damage, all armor, food, machines (like 100 Days at Sea's crab trap and
magnet): look at everything the games have and see what we should implement; everything needs action animations".

What the hits have (research, our words): 100 Days at Sea starts everyone with a hatchet, then swords/guns from
chests, traders, classes and boss chests (about 20-60 damage); machines on the raft unlocked by bonfire level: crab
trap (food on a timer, max 3), magnet (metal from the sea, max 2), sawmill, cooking pot, pizza oven, auto turret.
99 Nights: an axe to start, better axes/spears/guns from crafting and chests, armor from leather/iron with a % cut.
Sources: allthings.how "every weapon in 100 Days at Sea", bloxodes.com 100 Days at Sea weapons wiki and farming guide,
techwiser.com 100 Days at Sea mobs (all read 2026-12-09).

**Our rule:** few items, one clear next goal (CLAUDE.md "Few items"). Your best weapon is always the one in your hand
and your best armor is always worn: no menus, no choosing. Every item is something a flooded Gulf-coast beach town has.

## Weapons (GearService, Config GEAR_WEAPONS). Power = how much harder than the Paddle every hit is.
| # | Weapon | Power | How you get it | Feels like |
|---|---|---|---|---|
| 1 | Paddle | 1.0 | everyone starts with it | a wide swing |
| 2 | Crowbar | 1.5 | craft at the Workbench (Scrap 3, Plank 1); breaks into buildings twice as fast | quick hits |
| 3 | Boat Hook | 2.0 | craft, campfire level 2 (Plank 2, Scrap 3, Rope 1); reaches further | long poke |
| 4 | Machete | 2.6 | found: rare in Palm Street garages and the Bus Yard | fast slash |
| 5 | Big Sal's Wrench | 3.3 | Big Sal gives it when you beat him | heavy smash |
Ranged: **Slingshot** (built 2026-12-10: craft Plank + Rope + Plastic, or the first crate; gear, no bag slot; V hits a bird up to `SLINGSHOT.Range` 90 studs away with a pebble, 1 damage; no ammo, to keep it simple for kids). Next pass: Flare Gun (rare find; lights the night).

## Armor (worn automatically, the best one you own). Cut = less damage taken.
| Armor | Cut | How you get it |
|---|---|---|
| Life Jacket | 10% | craft (Plastic 4, Rope 1) |
| Hard Hat + Vest | 20% | found: Bus Yard garage, School |
| Wetsuit | 30% | found: Mall dept store (rare) |
| Barnacle Armor | 40% | craft, campfire level 4 (Scrap 6, Rope 2, Shell 4) |

## Food and drink (B-AI, with machines)
Raw fish (fishing) → Grilled Fish on the campfire (fills twice as much). Crab (crab trap) → Grilled Crab. Canned
Beans and Soda (found in stores). Coconut (palm trees on roofs: food + a little water). Rain Water (rain catcher).

## Machines on the raft (B-AI; built from crafted pieces like everything else)
| Machine | Makes | Every | Max | Cost / level |
|---|---|---|---|---|
| Crab Trap | a crab or fish, sometimes junk | 120 s | 3 | Plank 6, Rope 2 · campfire 2 |
| Scrap Magnet | Scrap, sometimes a rare find | 90 s | 2 | Scrap 10, Rope 2 · campfire 3 |
| Rain Catcher | Rain Water (more while it rains) | 60 s | 2 | Plastic 6, Rope 1 · campfire 1 |
| Grill | cooks raw fish/crab faster than the campfire | - | 1 | Scrap 6 · campfire 2 |

## Action animations (Studio AI generate_animation)
Swing (all melee), poke (Boat Hook), eat, drink, place/build, pull a trap. Each plays when the action happens.
