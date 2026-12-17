--!strict
-- Starts every service: Init() on all of them first, then Start() on all of them.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
-- Ensure ReplicatedStorage.Remotes exists immediately at server boot before world/map/boss generation
-- so clients never hang on WaitForChild("Remotes") during startup.
if not ReplicatedStorage:FindFirstChild("Remotes") then
	local remotes = Instance.new("Folder")
	remotes.Name = "Remotes"
	remotes.Parent = ReplicatedStorage
end

local Services = script.Parent:WaitForChild("Services")

local ORDER = {
	"SaveService",
	"MapService",
	"SolidService", -- nothing alive goes through things, creature safety net (Config.SOLID)
	"BreakInService", -- break-in boards/glass/doors + every prompt gets a way in (Config.BREAK_IN)
	"CrewService",
	"LobbyService", -- early: players must be marked InLobby before the raft/story/survival handlers see them
	"DayCycleService",
	"SurvivalService",
	"DownedService",
	"RescueCarryService", -- B-AI: carry a downed crewmate (reads DownedService attributes)
	"GearService",
	"ToolLookService", -- real looks for the rod in hand, the worn life jacket / armor and the Big Sack (Config.TOOL_MODELS)
	"HitMarkerService",
	"CombatFeelService", -- dodge i-frames, combo damage, hit feel (Config.COMBAT_FEEL)
	"BossVoiceService",
	"StoryVoiceService", -- StoryVoice F/M/N per player: Settings pick, else a guess from the avatar (Voice.luau, StoryWords)
	"InventoryService",
	"MutationService", -- mutated creatures (Config.MUTATIONS): mimics, birds, iguanas and mutants call Apply when they spawn
	"RaftService",
	"SupplyBenchService",
	"PlaceService",
	"RareFindService",
	"DebrisService",
	"CarryService",
	"FoodService", -- food in your hand (cooked meals, backpack fish), heal per food
	"DevilFruitService", -- fan-favorite mutated fruit powers (DevilFruitConfig)
	"GardenService", -- B-AI: raft garden (after RaftService + CarryService)
	"EarlyFoodService", -- snack crates on the deck when you get hungry or thirsty on days 1-3
	"MedkitService",
	"ReceiptService", -- the one MarketplaceService.ProcessReceipt (Robux self-revive)
	"BirdService",
	"NightHunterService",
	"HunterService", -- Florida Canal Alligators (Config.HUNTER_GATOR)
	"FishingService",
	"CraftingService",
	"ObjectiveService",
	"MimicService",
	"ActorService",
	"MutantService",
	"IguanaService",
	"DogService",
	"MachineService",
	"ShipsLogService",
	"StoryService",
	"PetService",
	"WaterLevelService",
	"SeaService",
	"TerrainShapeService", -- shoals, slopes and a rolling sea floor round each town's places (after the flat sea)
	"LightService",
	"CampService",
	"WorkerStashService", -- the worker crate: what saved helpers pull from the water (before HelperJobService)
	"HelperJobService",
	"TraderService",
	"BoatService",
	"SeaLootService",
	"AirService",
	"SwimService", -- better swimming: burst kick = dodge under water, air vents (after AirService)
	"PlayerSafetyService", -- safety net: under the sea floor / in the sky / falling forever -> back on the last solid spot
	"FallService", -- fall damage on hard landings (Config.FALL_DAMAGE; replaced the ragdoll tumble)
	"ChestService",
	"BottleService",
	"SeaEventsService", -- the newer random events (RandomEventService picks them, this runs them)
	"SeaEventsMoreService", -- 7 more of them (registers its kinds with SeaEventsService)
	"RandomEventService",
	"WhaleService",
	"DawnChestService",
	"SupplyDropService",
	"StormNightService", -- B-AI: some nights a storm instead of mimics; rainbow + bigger dawn chest
	"TreasureBottleService", -- B-AI: bottle -> note -> red buoy -> dive for a chest (uses Remotes.Explore)
	"PingService", -- B-AI: ping wheel (T / 📍): crew-only pins Look / Danger / Loot / Help
	"CutsceneService",
	"BossService",
	"HoodBossService",
	"BigLidService", -- A-AI: Big Lid, the chest mimic boss on the Lucky Gull wreck (one per crew raft)
	"FireBossService", -- A-AI realism-6: Big Mardi (Krewe Float Barn) and Scorchbill (airstrip fuel pad), the fire bosses
	"FinService", -- Fin, the backyard pool shark (Config.FIN): needs DebrisService.NetLanded
	"NeonService", -- Neon, the giant jellyfish under the water by the mall sign (underwater boss)
	"BigYellowService", -- Big Yellow, the school-bus hermit crab in the bus yard's back lot (night fight)
	"UpdateBossService", -- the 6 update bosses (Gulp, Pelly, Putt-Putt, Big Red, Cartzilla, The Keeper): HELD, off unless Config.UPDATE_BOSSES.Enabled
	"GunService", -- the five shooters (Config.GUNS): enemy services register their hit code with ShotNow in Init
	"OwnerAdminService", -- owner-only PC / controller / touch test menu (all actions rechecked on the server)
	"DeckDefenseService", -- raft defenses: Deck Pump Hose + Flare Launcher on a floor (Config.DECK_DEFENSE)
	"TrophyService", -- B-AI: boss trophies for the raft (watches Beat_<BossId>)
	"BossMinionService",
	"DiscoveryService",
	"ExploreService", -- landmarks to climb (water tower, lighthouse, church)
	"RaiderNestService", -- the raiders' nest the morning after a raider night; the evening horn before one
	"OldTootService", -- Old Toot, the tugboat mimic boss in every big (3rd) raider nest (needs RaiderNestService)
	"GunShopService", -- Sunny Bay Outdoors: the gun counter (a/guns-2; CampService sells through it)
	"OuterRingService", -- the outer ring: drive-in, radio mast, Coast Guard, airstrip (after ChestService, DiscoveryService)
	"PeekService", -- easter egg: Old Gus catches you watching through the binoculars, brings a cookie
	"ChopService", -- the Axe: palm islets to chop, faster break-ins
	"AlienService", -- the Deep Lights: a saucer some nights, Deeplings on the deck
	"AftermathService", -- what wins leave behind: saucer crash sites, Big Sal's aid room, the stadium team room
	"SantaBossService", -- Christmas Snow Biome ("Frostbite Cove") & Radiation Santa boss + origin cutscene
	"BackpackService", -- a backpack on every avatar (look only)
	"LookoutService", -- B-AI: a lookout + dated note beside every place (needs Remotes.Explore)
	"HoldoutService", -- cloud Claude: survivor-built stilt decks beside some places, with who moved in (Config.HOLDOUTS)
	"LeaderboardService",
	"ProgressService",
	"JobsService",
	"DailyChestService", -- the daily Diamond chest on the Dock (Config.DAILY_CHEST)
	"RejoinService",
	"ResumeService",
	"NpcBaseService", -- NPC bases from player build pieces (Config.NPC_BASES): market, helpers, fishers, chapel, raiders
	"GoalTalkService", -- people on the way: rescue exchanges, radio calls by day, talkers, traders, warners
	"RecapService", -- the run recap card when a run ends (SaveService calls it)
	"AnalyticsFunnelService", -- Creator Hub onboarding funnel (Loaded -> Raft -> Tool -> Swim -> Reward)
	"BlenderModels", -- loads the Blender rigged models once into ReplicatedStorage.BlenderModels (looks only)
}

local loaded = {}
for _, name in ORDER do
	local service = require(Services:WaitForChild(name)) :: any
	loaded[name] = service
	service.Init()
end

for _, name in ORDER do
	task.spawn(loaded[name].Start)
end
-- The run snapshot for "Your raft is waiting!" (SaveService.TakeResume) must read the raft before the services clear it
-- as you leave. SaveService, RaftService and CrewService also call it first thing in their own leave handlers (it runs
-- once), so it no longer depends on Roblox's handler order; this connection is just an extra early chance.
task.delay(3, function() -- (some Starts wait a moment before they connect theirs)
	game:GetService("Players").PlayerRemoving:Connect(loaded.SaveService.TakeResume)
end)

print("[100 Days in Sunny Bay] server started")
