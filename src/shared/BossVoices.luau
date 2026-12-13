--!strict
-- What each boss says out loud (A-AI 2026-12-09; story: docs/story.md §4a). Brother A: "each boss gets its voice,
-- personality, reaction sounds, 2-4 lines, the 4th usually rare". Lines 1-3 are picked at random; line 4 is rare
-- (RareChance). BossVoiceService picks and sends; BossVoice.client.luau speaks it (Roblox text-to-speech) + caption.
-- Voice: AudioTextToSpeech VoiceId (1 UK man, 3/5 US man, 9/10 retro, 11 host), Pitch in semitones (-12..12),
-- Speed 0.5..2 (Config.VOICES Boss_<key> wins when it has an entry). Grunt = a short sound played first (a reaction
-- noise), "" = none. Lines may use the story words {kid} {they} {them} {their} (StoryWords.luau: girl/boy/kid ...).

export type Boss = {
	Name: string,
	VoiceId: string,
	Pitch: number,
	Speed: number,
	Grunt: string,
	Silent: boolean?,
	Lines: { [string]: { string } },
}

local BossVoices = {
	RareChance = 0.12,
	MinGap = 2.5, -- seconds between two lines from the same boss
	HurtChance = 0.35, -- not every hit gets a line
	LowShare = 0.3, -- "Low" once, when its health drops below this share
	Hear = 220, -- studs: players this close hear it
	CaptionSeconds = 3.2,
}

BossVoices.Bosses = {
	BigSal = {
		Name = "Big Sal",
		VoiceId = "5",
		Pitch = -5,
		Speed = 0.9,
		Grunt = "rbxassetid://9120415873",
		Lines = {
			Wake = { "Hey! Those crates are for my people!", "Nobody lands on my roof!", "You kids again?", "I fixed every pipe here... and this is the thanks?" },
			Attack = { "Take out the trash!", "Cool off!", "Heads up!", "Pressure's up!" },
			Hurt = { "Ow! My valve!", "Hey, that's city property!", "I'm calling the landlord!" },
			Low = { "I can't... let go...", "Just a little more water...", "Mama always said I was stubborn." },
			Comeback = { "Not yet, {kid}!", "I'm not done!", "Just one more sip...", "The water says I stay!" },
			Beaten = { "I just wanted to keep them safe.", "Take the crates. Take care of them.", "Tell the kids on the third floor... I'm sorry." },
			PlayerDown = { "Stay down, {kid}.", "Told you.", "Somebody get that {kid} a towel." },
			Taunt = { "Phew! Hot day for this.", "That all you got?", "Come on, come on!", "I've fixed tougher leaks than you." },
		},
	},
	-- Neon (story.md "Neon, the jelly on the mall sign"): a jelly can't talk; the mall's old speaker on the sign still
	-- plays its shop announcements, crackling in time with the jelly's glow. A bright mall host voice.
	Neon = {
		Name = "Mall Speaker",
		VoiceId = "11",
		Pitch = 3,
		Speed = 1.05,
		Grunt = "",
		Lines = {
			Wake = { "Attention shoppers! The mall is... OPEN!", "Welcome to Sunny Bay Mall! Please... stay... forever.", "Ding dong! Lights on, everybody!", "Do not touch the display. It bites." },
			Attack = { "Flash sale!", "Everything must glow!", "Lights, please!", "Bzzzt! Price check!" },
			Hurt = { "Cleanup on aisle three!", "Ow! No refunds!", "Bzzt... ouch!" },
			Low = { "The mall is... closing soon...", "Lights... dimming...", "Last call, shoppers..." },
			Angry = { "Store manager to the sign! NOW!", "Super sale! Everything is ZAP!", "Overtime hours, everybody!" },
			Beaten = { "Thank you for shopping. Swim safe!", "The mall is now closed. Goodnight.", "Lights off. Going home..." },
			PlayerDown = { "Shopper down!", "Lost child at the front desk!", "Bzzt. Please stay calm." },
		},
	},
	-- The fire bosses (FireBossService; story.md "The fire bosses"). Big Mardi talks through the float's parade speaker,
	-- Scorchbill through the airstrip tower radio she nests beside (a crackly air-traffic voice).
	BigMardi = {
		Name = "Float Speaker",
		VoiceId = "9",
		Pitch = -2,
		Speed = 1.0,
		Grunt = "",
		Lines = {
			Wake = { "Let the good times... BURN!", "The parade is... STARTING!", "Throw me something, mister!", "Krewe of Pelicans, ROLL OUT!" },
			Attack = { "Hot beads!", "Here comes the float!", "Make way for the king!", "Fire in the parade!" },
			Hurt = { "Hey! Watch the paint!", "Ow! My paper face!", "Bzzt... no throwing!" },
			Low = { "The parade is... running late...", "Float... needs a push...", "Out of gas... almost..." },
			Angry = { "MARDI GRAS MODE!", "Everybody gets BEADS!", "The tank is leaking! Ha!" },
			Beaten = { "Parade's over... see you next year...", "Happy Mardi Gras... ssss...", "The king is going for a swim." },
			PlayerDown = { "Somebody missed the beads!", "Down on the parade route!", "The parade waits for no one!" },
			Stun = { "Kff-kff... who shut the gas?!", "Hey! My fire!", "Cough! Cough!" },
		},
	},
	Scorchbill = {
		Name = "Tower Radio",
		VoiceId = "11",
		Pitch = -1,
		Speed = 1.1,
		Grunt = "",
		Lines = {
			Wake = { "Tower to all birds: cleared to BURN!", "Mayday, mayday... just kidding. SKRAAA!", "Runway is hot. Very hot." },
			Attack = { "Coming in low!", "Fuel drop!", "Incoming!", "Clear the runway!" },
			Hurt = { "Bird strike! Bird strike!", "Ow! Turbulence!", "Skraa... ow!" },
			Low = { "Losing altitude...", "Fuel... low...", "Requesting... a landing..." },
			Angry = { "THE TANK IS ON FIRE!", "Afterburners ON!", "Full throttle, SKRAAA!" },
			Beaten = { "Tower... signing off...", "Flight cancelled. Flying home.", "Over and out..." },
			PlayerDown = { "Passenger down!", "That's a hard landing!", "Ground crew, clean up!" },
			Stun = { "My eyes! The lights!", "Too bright! Too bright!", "Skraa! Can't see!" },
		},
	},
	SpecimenX = {
		Name = "Lab Speaker",
		VoiceId = "11",
		Pitch = -4,
		Speed = 0.9,
		Grunt = "",
		Lines = {
			Wake = { "Specimen awake. Specimen awake.", "Containment... failed.", "Warning. Do not wake." },
			Attack = { "Temperature rising.", "Warning. Warning.", "Specimen hostile." },
			Hurt = { "Specimen damaged.", "Error.", "Alert." },
			Low = { "Specimen... weak.", "Life signs... low.", "Cooling... needed." },
			Angry = { "Temperature critical!", "Growth unstable!", "All units, run!" },
			Beaten = { "Specimen down. Experiment over.", "Lab closed.", "Goodbye, Specimen X." },
			PlayerDown = { "Visitor down.", "Human... sleeping.", "One less visitor." },
			Stun = { "Coolant on. Specimen frozen.", "Cold. Cold. Cold.", "Below four degrees." },
		},
	},
	Shellback = {
		Name = "Shellback",
		VoiceId = "9",
		Pitch = 2,
		Speed = 1.1,
		Grunt = "rbxassetid://74991546350354",
		Lines = {
			Wake = { "Welcome to the Sunny Bay Sharks home game!", "Please rise for... for... bzzt!", "Kick-off in three... two...", "Tonight's crowd: one crab." },
			Attack = { "Flag on the play!", "Here comes the blitz!", "Halftime show!", "Snacks are now... closed. Forever." },
			Hurt = { "Fumble!", "Ouch, that's a penalty!", "Timeout, timeout!", "Ref! Ref!" },
			Low = { "Two-minute warning!", "The Sharks are... losing...", "Final score... unknown." },
			Comeback = { "Overtime!", "We're going to overtime!", "The crowd goes wild!", "Nobody leaves early!" },
			Beaten = { "Game over. Drive home safe.", "That's the final buzzer!", "Thanks for coming. Please... find the exits." },
			PlayerDown = { "Sacked!", "And they're down!", "Somebody check the injury report." },
			Taunt = { "Give me a clap! Clap clap!", "The crowd goes... clack clack!", "Is that the best play?", "Wave! Everybody do the wave!" },
		},
	},
	-- Iggy Rex (story.md "Day 100 boss"): Rex the pipe foreman, half lizard and half crab now. A gruff work boss who
	-- still talks like he's on the job; hisses and clicks between words.
	Iggy = {
		Name = "Iggy Rex",
		VoiceId = "3",
		Pitch = -6,
		Speed = 0.95,
		Grunt = "rbxassetid://74991546350354",
		Lines = {
			Wake = { "Hssss! This is MY tower!", "Hard hats on! Hssss!", "Nobody passes the tower!", "Shift starts... NOW!" },
			Attack = { "Snip snap!", "Tail coming through!", "Hssss! Gotcha!", "Coffee break is OVER!" },
			Hurt = { "Ow! My flap!", "Hey! Watch the throat!", "Hssss!", "Safety first, {kid}!" },
			Low = { "So... sleepy... sun...", "My hat... is slipping...", "Who... am I...?" },
			Comeback = { "Now I'm REALLY mad! Hssss!", "Back to work!", "Snap snap SNAP!", "Overtime, hssss!" },
			Beaten = { "Hssss... huh? Where am I?", "My head... my hat...", "I... I remember..." },
			PlayerDown = { "Clocked out!", "Hssss! Lunch break!", "Shift over for you!" },
			Taunt = { "Hard hat on tight! Hssss!", "Too slow, {kid}!", "Mmm, bugs! Hssss!", "Safety first... for ME!" },
		},
	},
	-- Big Lid (story.md §4b): the chest mimic on the Lucky Gull that swallowed Deepwell's pay chest and now thinks it
	-- IS the pay chest. Greedy, grumpy, a bit of a baby: burps, sulks, counts its coins. Creaky wood groan first.
	BigLid = {
		Name = "Big Lid",
		VoiceId = "9",
		Pitch = -8,
		Speed = 0.85,
		Grunt = "rbxassetid://9120829478",
		Lines = {
			Wake = { "MINE! All mine!", "Hands off my gold!", "Who's poking my coins?", "Payday is CANCELLED!" },
			Attack = { "Chomp!", "Back off!", "Coin shower!", "Snap snap!" },
			Hurt = { "Ow! My keyhole!", "Hey! No peeking!", "Ouchie!", "That tickles... NOT!" },
			Low = { "My lid... is wobbly...", "Okay okay... one coin?", "I'm just a little box..." },
			Beaten = { "Burp... fine. Take it.", "My shiny coins...", "Ugh... I feel empty." },
			PlayerDown = { "Ha! Locked out!", "Stay out of my box!", "Gulp!" },
		},
	},
	-- Old Toot (story.md "Old Toot"): the old harbour tug in the big raider nests. Sleepy, proud, a bit deaf; talks
	-- like a grandpa sailor and toots instead of shouting. Never mean.
	OldToot = {
		Name = "Old Toot",
		VoiceId = "3",
		Pitch = -6,
		Speed = 0.8,
		Grunt = "rbxassetid://9113467357",
		Lines = {
			Wake = { "Who woke Old Toot?", "Toot toot! My harbor!", "Off my buoys, young'uns!", "Barge seven? Is that you?" },
			Attack = { "TOOOOT!", "Full steam!", "Coming through!", "Tire time!" },
			Hurt = { "Ow! My stack!", "Hey, I'm an antique!", "Watch the paint!" },
			Low = { "Running out... of steam...", "My boiler... is tired...", "Just one more push..." },
			Beaten = { "Toot... toot.", "Time for a nap...", "Back to the bottom I go." },
			PlayerDown = { "Man overboard!", "Toot! Gotcha!", "Mind the wake!" },
		},
	},
	-- Fin (story.md §4b "Fin"): the backyard pool shark, a cheerful show-off who thinks the pool is his stage. Never
	-- mean, just proud; sulks when he loses.
	Fin = {
		Name = "Fin",
		VoiceId = "11",
		Pitch = 4,
		Speed = 1.15,
		Grunt = "",
		Lines = {
			Wake = { "Ta-daa! Welcome to Fin's pool!", "No running by the pool! Except me!", "Watch this! Watch this!", "Did you bring snacks? No? Okay!" },
			Attack = { "Cannonball!", "Here comes the big splash!", "Shark attack! Haha, just kidding... mostly!", "Fin-tastic!" },
			Hurt = { "Hey! No nets in my pool!", "Ow, my gill!", "That tickles!", "Not fair! I was showing off!" },
			Low = { "Hmph. I'm going to the deep end.", "I'm not crying, it's pool water!", "Nobody likes a sore loser... but I am one." },
			Beaten = { "Okay, okay... you win the pool.", "So... dizzy... the pool is spinning...", "Best... pool party... ever.", "Can I still be lifeguard?" },
			PlayerDown = { "Splash! Gotcha!", "Out of the pool!", "Ten points for that splash!" },
		},
	},
	-- Big Yellow can't talk (it honks): Lil Kev, a kid camping on the bus yard office roof, calls it out.
	-- Silent = captions only (no voice for Kev yet; BossVoice.client skips the text-to-speech).
	BigYellow = {
		Name = "Lil Kev",
		VoiceId = "3",
		Pitch = 5,
		Speed = 1.15,
		Grunt = "",
		Silent = true,
		Lines = {
			Day = { "Shh! Bus 7 sleeps all day.", "Come back at night. It wakes up.", "Don't poke the bus. Trust me." },
			Night = { "Headlights on! Bus 7 is awake!", "It's looking for snacks again!", "Hide! No wait, fight it!" },
			Poke = { "It honked! Run!", "Told you. Don't poke it." },
			Wake = { "Bus 7 woke up! Watch the lights!", "It honks before it charges!", "Hit its back door!" },
			Attack = { "Lights flash! Jump aside!", "Claw! Step back!", "Red means move!" },
			Tired = { "Back door's open! Hit it!", "It's tired! Hit the pink!" },
			Hurt = { "Yes! Right in the belly!", "It hates that!", "Again! Again!" },
			Clang = { "Not the metal! The back door!", "Clang! Wrong spot!" },
			Hide = { "Doors shut! Little crabs!", "It's hiding! Get the little ones!" },
			Angry = { "Red lights! It's mad now!", "Two charges now! Careful!" },
			Low = { "It's almost done!", "One more good hit!" },
			Beaten = { "It's taking my kiddie pool!", "Bye Bus 7! Bye!", "It looks happy now." },
			PlayerDown = { "Get up! It's turning!", "Ouch! You okay?" },
		},
	},
} :: { [string]: Boss }

-- Lines 1..3 (or 1..2 when there are 3) at random; the last of 3-4 lines is the rare one.
function BossVoices.Pick(list: { string }, roll: number?, pickRoll: number?): string
	local n = #list
	if n <= 2 then
		return list[math.random(1, n)]
	end
	local r = roll or math.random()
	if r < BossVoices.RareChance then
		return list[n]
	end
	local common = n - 1
	local i = if pickRoll then math.clamp(math.floor(pickRoll * common) + 1, 1, common) else math.random(1, common)
	return list[i]
end

return BossVoices
