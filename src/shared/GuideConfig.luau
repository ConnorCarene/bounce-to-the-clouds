--[[
	GuideConfig: the new-player guide, as data (docs/new-player-guide.md).

	The guide follows the Climb Log. While a player is in one of Chapters (Meadow Hills only), arrows
	lead to what their current step needs, and the step's giver says how in a small pop-up.

	- Steps: said when a Climb Log step starts, by the step's own giver (QuestConfig). Talking to
	  that NPC says it again.
	- Stops: the places the arrows lead to. `label` is the word beside the arrow; `lines`, if any,
	  are said the first time the player is sent there, once a visit. src/client/Guide/GuideArrows
	  decides which stop comes next.
	- Npcs: the hub's NPCs. `name` matches a QuestConfig giver, `faces` is the point its model looks
	  at (NpcSpots, for its portrait), `hello` is said the first time a new player walks by, and
	  `chat` is what it says when you talk to it and it has no step for you.

	Lines are short on purpose: about 80 letters is two lines on a phone. Don't promise what isn't in the game.
]]

local GuideConfig = {}

export type Npc = {
	name: string,
	color: Color3,
	faces: Vector3,
	-- How its portrait is taken (NpcDialogue): degrees round from the front, studs of it in frame,
	-- and how far to shift the frame forward (the way it faces) from its eyes.
	portrait: { yaw: number, span: number, forward: number }?,
	hello: string?,
	chat: { string },
}

-- Climb Log chapters that get arrows and step pop-ups.
GuideConfig.Chapters = { 1 }

-- A pop-up waits this long after a step starts, so the quest card's "Done!" shows first, seconds.
GuideConfig.StepDelay = 1.2
-- Each line stays for ReadBase + ReadPerLetter * its letters, then the next one shows (a tap skips).
GuideConfig.ReadBase = 2.2
GuideConfig.ReadPerLetter = 0.055
GuideConfig.LettersPerSecond = 55

-- How close you must be to talk to an NPC, and for its hello, studs.
GuideConfig.TalkRange = 14
GuideConfig.HelloRange = 18

GuideConfig.Trail = {
	Count = 8, -- arrows on the ground at once
	Spacing = 5, -- studs between them
	Start = 5, -- the first one's distance ahead of you
	Speed = 7, -- how fast they run forward, studs a second
	StopShort = 5, -- none closer to the target than this
	Color = Color3.fromHex("FFC02E"),
}

GuideConfig.Steps = {
	c1_catch = {
		"Hi, I'm Puff! Critters hide up on Daisy Loop. Let's catch one!",
		"Follow the yellow arrows to the stepping stones.",
	},
	c1_home = {
		"You caught one! Careful, if you fall you drop it.",
		"Pop it in the Cloud Mailbox and it flies home to your pen.",
	},
	c1_perfect = {
		"Coach Boing here! More Bounce means higher launches.",
		"Hop on the springboard at your plot and press Train.",
		"Tap when the hand hits the gold. That's a Perfect!",
	},
	c1_pen3 = {
		"Critters in your pen earn Coins the whole time you play.",
		"Let's fill it up. Get 3 critters in there!",
	},
	c1_coil = {
		"Time for a better board! The Coil Spring gives 3 times the Bounce.",
		"It costs 250 Coins. Press Upgrade while you train.",
	},
	c1_try = {
		"Launchmaster Pip! See the launchpads round the plaza?",
		"Step on the Kite Cliffs one. If you fall short, a cloud brings you back.",
	},
	c1_reach = {
		"Great try! You need 1,000 Bounce to reach Kite Cliffs.",
		"Train up on your springboard, then come and launch!",
	},
} :: { [string]: { string } }

GuideConfig.Stops = {
	start = { label = "Daisy Loop" },
	climb = {
		label = "Jump!",
		speaker = "Puff",
		lines = { "Hop from stone to stone. If you fall, you go back to your last rest stone." },
	},
	hunt = {
		label = "Critter near here",
		speaker = "Puff",
		lines = { "One of these is hiding a critter. Watch for one that wiggles, peeks or snores, then poke it!" },
	},
	mailbox = { label = "Cloud Mailbox" },
	plot = { label = "Your plot" },
	board = { label = "Springboard" },
	saving = {
		label = "",
		speaker = "Coach Boing",
		lines = { "Not enough Coins yet. Your critters earn more every second!" },
	},
	pad = { label = "Kite Cliffs" },
	-- Up on the islands with something to do down at the hub: the Spawn button glows, then Plot.
	useSpawn = {
		label = "",
		speaker = "Puff",
		lines = { "Quick way down: tap the glowing Spawn button at the top." },
	},
	usePlot = {
		label = "Your plot",
		speaker = "Puff",
		lines = { "Tap the glowing Plot button to zip straight home." },
	},
}

-- Workspace.NPCShowcase model name -> who it is.
GuideConfig.Npcs = {
	Launchmaster_Pip = {
		name = "Launchmaster Pip",
		color = Color3.fromHex("E0604F"),
		faces = Vector3.zero,
		hello = "Launchmaster Pip, at your service! These pads fire you into the sky.",
		chat = {
			"More Bounce, higher floors. The number on a pad is what you need.",
			"Fell short? No shame in it. A cloud will bring you back down.",
			"You can't launch with a critter on your head. Drop it off first!",
		},
	},
	Coach_Boing = {
		name = "Coach Boing",
		color = Color3.fromHex("2A80D2"),
		faces = Vector3.zero,
		hello = "Coach Boing! Your springboard is waiting on your plot.",
		chat = {
			"Hits in a row are worth more and more, up to 3 times the Bounce.",
			"Perfects count double. Watch for the gold!",
			"Saved some Coins? Upgrade your board and every bounce pays more.",
		},
	},
	Wendell = {
		name = "Wendell",
		color = Color3.fromHex("2F8F83"),
		faces = Vector3.zero,
		-- More from the side: his bill covers his face from the front.
		portrait = { yaw = 40, span = 4.4, forward = 0.4 },
		hello = "Wendell's the name. I bring three new quests every day!",
		chat = {
			"Tap the quest card at the top, then Daily, to see today's three.",
			"Finish all three for bonus Feathers.",
			"Don't like a daily quest? You can swap one for free each day.",
		},
	},
	Tally = {
		name = "Tally",
		color = Color3.fromHex("C2602B"),
		faces = Vector3.zero,
		hello = "I'm Tally! My Cloud Market isn't open yet, but say hi any time.",
		chat = {
			"Still stocking the shelves! The Cloud Market opens soon.",
			"Bigger critters earn more Coins. Rare colors do too!",
			"Only critters in your pen earn Coins, so put your best ones there.",
		},
	},
	Bramblewick = {
		name = "Professor Bramblewick",
		color = Color3.fromHex("4E8A3E"),
		faces = Vector3.new(-58, 0, -150),
		hello = "Ah, a fellow naturalist! Critters hide just up those stones.",
		chat = {
			"Eight kinds live on each floor. Tap Index to see who you've met.",
			"Only the real one gives itself away: a twitch, a peek, a little snore.",
			"The rarest critters live at the Summit. Do mind the drop.",
		},
	},
} :: { [string]: Npc }

function GuideConfig.isGuided(chapter: number): boolean
	return table.find(GuideConfig.Chapters, chapter) ~= nil
end

return GuideConfig
