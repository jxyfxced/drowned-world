--!strict
-- How every person in the game looks (brother A 2026-12-09: "NPCs should look like other games' NPCs, the body
-- type"): the normal Roblox avatar body (R15, blocky) wearing catalog clothes, hair and a face, the way NPCs in
-- most Roblox games are made. ActorService (server) builds one model per name into ReplicatedStorage.CutsceneActors;
-- the movie (CutsceneSets) and the helper camps (CampService) both use those models, so a helper you meet at sea is
-- the same person you saw in the movie.
-- Shirt / Pants = classic clothing asset ids; Hair = hair accessory ids (comma list, "" = bald); Face = face id;
-- Skin = body colour; Legs = leg colour where the pants have no texture; Hat = a code-built hat (ActorService.Hat):
-- "Cap" | "Straw" | "Nurse" | "Bucket" | "Paper" | "Band" | "Hard"; Scale = body size (kids 0.75).
-- Wear = more catalog accessories, by HumanoidDescription field (FaceAccessory = glasses, WaistAccessory = a belt...);
-- Props = small code-built things on the body (ActorService.Props): "Whistle" | "Stethoscope" | "Apron" | "Scoop" |
-- "Wrench" | "Rag" | "BaitBucket" | "Watch" | "Moustache" (brother A 2026-12-10: "missing people: more detail, more accessories").
-- Ids are free-to-wear catalog items (an NPC wears them without owning them); swap any id here, no code change.

export type Look = {
	Shirt: number,
	Pants: number,
	Hair: string,
	Face: number,
	Skin: Color3,
	Legs: Color3?,
	Hat: string?,
	HatColor: Color3?,
	Scale: number?,
	Wear: { [string]: string }?,
	Props: { string }?,
}

local C = Color3.fromRGB

local NpcLooks: { [string]: Look } = {
	-- The helpers (Config.CAMP.Helpers) and the movie's grown-ups.
	Hank = { Shirt = 7444471847, Pants = 203906064, Hair = "27171262", Face = 86487700, Skin = C(196, 140, 100), Hat = "Cap", HatColor = C(220, 60, 50), Wear = { WaistAccessory = "80713227268380" }, Props = { "Rag", "Wrench", "Watch" } },
	Rosa = { Shirt = 81685448506120, Pants = 4831133446, Hair = "3814496544", Face = 209995366, Skin = C(170, 112, 80), Hat = "Straw", HatColor = C(230, 200, 120), Wear = { FaceAccessory = "116755543753352" }, Props = { "BaitBucket", "Watch" } },
	["Coach Dale"] = { Shirt = 92363826850916, Pants = 92580907715261, Hair = "", Face = 7074786, Skin = C(120, 80, 56), Hat = "Band", HatColor = C(255, 255, 255), Scale = 1.08, Props = { "Whistle", "Watch" } },
	["Nurse June"] = { Shirt = 1055692307, Pants = 134311133355357, Hair = "13655562", Face = 7317793, Skin = C(234, 192, 160), Legs = C(60, 190, 180), Hat = "Nurse", HatColor = C(255, 255, 255), Wear = { FaceAccessory = "93014436321898" }, Props = { "Stethoscope", "Watch" } },
	["Grandpa Joe"] = { Shirt = 6054104526, Pants = 7214407214, Hair = "12270145", Face = 7075434, Skin = C(226, 180, 150), Hat = "Bucket", HatColor = C(110, 130, 90), Wear = { FaceAccessory = "75860614660627" }, Props = { "Wrench", "Rag" } },
	Mo = { Shirt = 12015198973, Pants = 7967531206, Hair = "3814450142", Face = 20722130, Skin = C(150, 100, 70), Hat = "Paper", HatColor = C(255, 255, 255), Props = { "Apron", "Scoop" } },
	-- The trader (TraderService; story.md "Captain Lou"): orange fisherman's vest, a navy cap.
	-- Rex Marlow, the Deepwell pipe man (story.md "Day 100 boss"): Iggy Rex turned back into a man. Orange vest,
	-- orange hard hat, a bushy moustache.
	Rex = { Shirt = 733260904, Pants = 7214407214, Hair = "", Face = 7074786, Skin = C(214, 160, 120), Hat = "Hard", HatColor = C(255, 140, 30), Scale = 1.05, Props = { "Moustache", "Watch" } },
	-- Sal, the Seashell Apartments super, before the Hollow water changed him (Big Sal's origin scene, CineOrigins).
	Sal = { Shirt = 7444471847, Pants = 7214407214, Hair = "", Face = 86487700, Skin = C(200, 150, 112), Hat = "Cap", HatColor = C(40, 70, 130), Scale = 1.12, Props = { "Moustache", "Rag", "Wrench" } },
	["Captain Lou"] = { Shirt = 733260904, Pants = 203906064, Hair = "", Face = 86487700, Skin = C(150, 104, 72), Hat = "Cap", HatColor = C(30, 50, 90), Wear = { FaceAccessory = "116755543753352" }, Props = { "Watch", "Rag" } },
	Mom = { Shirt = 11434261929, Pants = 4831133446, Hair = "12819292", Face = 209995366, Skin = C(234, 192, 160) },
	["Lily's Mom"] = { Shirt = 5833025308, Pants = 8046599603, Hair = "376548738", Face = 616380929, Skin = C(170, 120, 90) },
	-- Old Gus, the neighbour on the roof (PeekService easter egg): straw hat, a friendly smile.
	["Old Gus"] = { Shirt = 6054104526, Pants = 203906064, Hair = "12270145", Face = 144075659, Skin = C(196, 140, 100), Hat = "Straw", HatColor = C(225, 195, 120), Props = { "Watch" } },
	-- Kids.
	Max = { Shirt = 5451063196, Pants = 6453058049, Hair = "20372960", Face = 7699174, Skin = C(234, 192, 160), Scale = 0.75 },
	Brother = { Shirt = 15773319820, Pants = 12465054486, Hair = "30332157", Face = 15885121, Skin = C(234, 192, 160), Scale = 0.7 },
	Lily = { Shirt = 6536517031, Pants = 6815756718, Hair = "9244148336", Face = 209995366, Skin = C(170, 120, 90), Scale = 0.72 },
	-- Townspeople in the movie (CutsceneSets townie look 1..6).
	Townie1 = { Shirt = 102508999734655, Pants = 5837659420, Hair = "212971747", Face = 616380929, Skin = C(196, 140, 100) },
	Townie2 = { Shirt = 8875986027, Pants = 6815756718, Hair = "2956239660", Face = 144075659, Skin = C(234, 192, 160) },
	Townie3 = { Shirt = 5503867199, Pants = 4831133446, Hair = "13655562", Face = 7317793, Skin = C(120, 80, 56) },
	Townie4 = { Shirt = 17662516030, Pants = 92580907715261, Hair = "212971747", Face = 20722130, Skin = C(226, 180, 150) },
	Townie5 = { Shirt = 119378618868824, Pants = 12465054486, Hair = "3814496544", Face = 209995366, Skin = C(150, 100, 70) },
	Townie6 = { Shirt = 6413442897, Pants = 114380984409544, Hair = "376548738", Face = 7074786, Skin = C(170, 120, 90) },
	-- Soggies (mutated people, MutantService): torn clothes, grey-green skin, sad zombie faces.
	Soggy1 = { Shirt = 2892310041, Pants = 11941684235, Hair = "20372960", Face = 7131361, Skin = C(170, 176, 160) },
	Soggy2 = { Shirt = 17654390601, Pants = 7443422317, Hair = "12819292", Face = 7506136, Skin = C(160, 170, 168) },
	Soggy3 = { Shirt = 102508999734655, Pants = 11941684235, Hair = "", Face = 7131361, Skin = C(176, 174, 154) },
}

return NpcLooks
