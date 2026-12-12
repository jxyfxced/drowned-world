--!strict
-- What enemies say (A-AI 2026-12-12; brother A: "Enemies and bosses too"). Short, silly, never scary for little kids:
-- Soggies groan and mumble, raiders shout short calls, Deeplings gurgle, crabs and raccoons chitter, mimics giggle.
-- Two lines per moment keep the set small, so they stay loaded and replay for free (Voice.Grunt).
-- Kind -> Config.VOICES "Enemy_<kind>". Moments: Aggro (spots you), Attack (winds up), Hurt (gets hit), Beaten.
-- A missing moment = no sound (a beaten Soggy turns back into a person, who talks: MutantService TurnBackLines).

local EnemyVoices: { [string]: { [string]: { string } } } = {
	Soggy = {
		Aggro = { "Uuurrgh...", "Mmmm... soggy..." },
		Attack = { "Hnnngh!", "Graaah!" },
		Hurt = { "Oof!", "Owww..." },
	},
	Raider = {
		Aggro = { "Get them!", "Raid time!" },
		Attack = { "Hyah!", "Take that!" },
		Hurt = { "Oof!", "Hey!" },
		Beaten = { "Retreat!", "I am out of here!" },
	},
	Deepling = {
		Aggro = { "Blub blub!", "Glurp?" },
		Attack = { "Blorp!", "Gloop!" },
		Hurt = { "Bluh!", "Glub!" },
		Beaten = { "Bloooop...", "Blub..." },
	},
	Crab = {
		Aggro = { "Chk chk chk!", "Click clack!" },
		Attack = { "Snip!", "Snap snap!" },
		Hurt = { "Eek!", "Chk!" },
		Beaten = { "Chk... chk..." },
	},
	Raccoon = {
		Aggro = { "Chitter chitter!", "Mine mine!" },
		Attack = { "Hiss!", "Yip yip!" },
		Hurt = { "Yip!", "Eep!" },
		Beaten = { "Eep eep!" },
	},
	Mimic = {
		Aggro = { "Hee hee hee...", "Heh heh heh..." },
		Attack = { "Hee hee!", "Boo!" },
		Hurt = { "Eek!", "Hee... ow!" },
		Beaten = { "Hee... hee..." },
	},
}

return EnemyVoices
