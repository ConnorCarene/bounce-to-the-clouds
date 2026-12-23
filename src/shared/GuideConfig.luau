--[[
	GuideConfig: the new-player guide, as data (docs/new-player-guide.md).

	The guide follows the Climb Log. While a player is in one of Chapters (Meadow Hills only), arrows
	lead to what their current step needs, and the step's giver says how in a small pop-up.

	- Steps: said when a guided Climb Log step starts, by the step's own giver (QuestConfig). On any
	  floor, talking to that NPC says it (again).
	- Stops: the places the arrows lead to. `label` is the word beside the arrow; `lines`, if any,
	  are said the first time the player is sent there, once a visit. src/client/Guide/GuideArrows
	  decides which stop comes next.
	- Npcs: every NPC, hub and floors (docs/npcs.md). `name` matches a QuestConfig giver, `hello` is
	  said the first time a new player walks by (`greets`: any player, once a visit), `chat` is what
	  it says when you talk to it and it has no step for you, `opens` adds a second prompt that opens
	  a menu, and `motion` is how it moves (NpcMotion). Its model faces its pivot's LookVector.

	Lines are short on purpose: about 80 letters is two lines on a phone. Don't promise what isn't in the game.
]]

local GuideConfig = {}

-- How an NPC moves. Anything left out gets NpcMotion's own default.
export type Motion = {
	arm: string?, -- the arm it talks with: "Left" (default) or "Right"
	lift: number?, -- how far that arm lifts while it talks, degrees out to the side
	forward: number?, -- and forward, degrees
	pace: number?, -- how lively it idles: 1 is normal
	hop: number?, -- studs it bounces on the spot, for the ones that can't stand still
}

export type Npc = {
	name: string,
	color: Color3,
	-- How its portrait is taken (NpcDialogue): degrees round from the front, studs of it in frame,
	-- and how far to shift the frame forward (the way it faces) from its eyes.
	portrait: { yaw: number, span: number, forward: number }?,
	hello: string?,
	greets: boolean?,
	chat: { string },
	opens: { menu: string, label: string }?, -- menu: "climbLog", "daily", "index" or "critters" (NpcTalk)
	motion: Motion?,
}

-- Climb Log chapters that get arrows and step pop-ups.
GuideConfig.Chapters = { 1 }

-- A pop-up waits this long after a step starts, so the quest card's "Done!" shows first, seconds.
GuideConfig.StepDelay = 1.2
-- Each line stays for ReadBase + ReadPerLetter * its letters, then the next one shows (a tap skips).
GuideConfig.ReadBase = 2.2
GuideConfig.ReadPerLetter = 0.055
-- How fast a line types out, before the speaker's own pace (VoiceConfig), and its rests after . ! ? and
-- after , : ; in seconds.
GuideConfig.LettersPerSecond = 32
GuideConfig.PauseLong = 0.28
GuideConfig.PauseShort = 0.12
-- The whole line is up for at least this long before the next one, seconds.
GuideConfig.ReadAfter = 1.4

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
	c2_kite = {
		"Welcome to Kite Cliffs! Critters hide among my kites up here.",
		"Mine fly with the wind. If a tail flicks the other way, poke it!",
	},
	c2_bank = {
		"Got one? Find a Cloud Mailbox by the end of the rooftops.",
		"Pop it in and it flies home, no climbing down.",
	},
	c2_spur = {
		"Rooftop Strings is next: over the roofs and along the string bridges.",
		"Take a run-up for the long gaps.",
	},
	c2_summit = {
		"The Crow's Nest is the very top. The path winds round the peak.",
		"Reach the rest pad halfway and the lift cloud can bring you back to it.",
	},
	c2_trampoline = {
		"Ready for the Trampoline? Save your Coins and upgrade at your springboard.",
		"Fill your pen first. More critters, more Coins!",
	},
	c2_bounce = {
		"5,000 Bounce gets you to Rainbow Rafters. Keep training!",
	},
	c3_reach = {
		"You've got the Bounce! Step on the Rainbow Rafters pad.",
	},
	c3_catch = {
		"Critters love it by the Mirror Lake. Puddles, barrels, lily pads...",
		"Stand still. Real still. Now watch for ripples.",
	},
	c3_spur = {
		"The Prism Garden's up in the rafters. The light bridges blink.",
		"Wait for one to come back, then cross. No rush.",
	},
	c3_summit = {
		"See that rainbow? You can climb it, all the way to the Cloud Loft.",
		"Jump again in the air for the wide gaps. Then slide home.",
	},
	c3_bounce = {
		"22,000 Bounce gets you to Thunder Shelf. Keep training!",
	},
	c4_reach = {
		"That's the Bounce! Step on the Thunder Shelf pad. Hold on to your hat.",
	},
	c4_catch = {
		"Everything up here crackles. Only a critter keeps the beat!",
		"One, two, one, two... Hear it? See it? That's the one to poke!",
	},
	c4_spur = {
		"The Jar Garden's up past the big shelves. Mind the gusts!",
		"Streaks in the air mean wind is coming. Get behind a crate.",
	},
	c4_summit = {
		"Now the big one! Up the steam over the Great Kettle.",
		"Jump on my drums and they'll throw you. BOOM!",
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

-- How close you must be before an NPC turns its head to you, studs.
GuideConfig.LookRange = 26

-- Workspace.NPCShowcase model name -> who it is.
GuideConfig.Npcs = {
	Launchmaster_Pip = {
		name = "Launchmaster Pip",
		color = Color3.fromHex("E0604F"),
		hello = "Launchmaster Pip, at your service! These pads fire you into the sky.",
		chat = {
			"More Bounce, higher floors. The number on a pad is what you need.",
			"Fell short? No shame in it. A cloud will bring you back down.",
			"You can't launch with a critter on your head. Drop it off first!",
		},
		opens = { menu = "climbLog", label = "Climb Log" },
		motion = { arm = "Right", lift = 14, forward = 0, pace = 1.2 },
	},
	Coach_Boing = {
		name = "Coach Boing",
		color = Color3.fromHex("2A80D2"),
		hello = "Coach Boing! Your springboard is waiting on your plot.",
		chat = {
			"Hits in a row are worth more and more, up to 3 times the Bounce.",
			"Perfects count double. Watch for the gold!",
			"Saved some Coins? Upgrade your board and every bounce pays more.",
		},
		motion = { arm = "Left", lift = 20, forward = 25, pace = 1.4, hop = 0.22 },
	},
	Wendell = {
		name = "Wendell",
		color = Color3.fromHex("2F8F83"),
		-- More from the side: his bill covers his face from the front.
		portrait = { yaw = 40, span = 4.4, forward = 0.4 },
		hello = "Wendell's the name. I bring three new quests every day!",
		chat = {
			"Tap the quest card at the top, then Daily, to see today's three.",
			"Finish all three for bonus Feathers.",
			"Don't like a daily quest? You can swap one for free each day.",
		},
		opens = { menu = "daily", label = "Daily quests" },
		motion = { arm = "Left", lift = 30, forward = 10 },
	},
	Tally = {
		name = "Tally",
		color = Color3.fromHex("C2602B"),
		hello = "I'm Tally! Got spare critters? I'll swap them for Coins.",
		chat = {
			"Open Critters and pick one to sell. Critters in your pen are safe.",
			"Three the same can combine into a bigger one. It can fail, but you always keep one.",
			"Bigger critters earn more Coins. Rare colors do too!",
			"Only critters in your pen earn Coins, so put your best ones there.",
		},
		opens = { menu = "critters", label = "Sell critters" },
		motion = { arm = "Left", lift = 8, forward = 10, pace = 1.1 },
	},
	Bramblewick = {
		name = "Professor Bramblewick",
		color = Color3.fromHex("4E8A3E"),
		hello = "Ah, a fellow naturalist! Critters hide just up those stones.",
		chat = {
			"Eight kinds live on each floor. Tap Index to see who you've met.",
			"Only the real one gives itself away: a twitch, a peek, a little snore.",
			"The rarest critters live at the Summit. Do mind the drop.",
		},
		opens = { menu = "index", label = "Critter Index" },
		motion = { arm = "Right", lift = 8, forward = 8, pace = 0.6 },
	},
	Hazel_Burr = {
		name = "Hazel Burr",
		color = Color3.fromHex("5E8F58"),
		hello = "Up already? Welcome to Windmill, dear. I'm Hazel, the miller.",
		greets = true,
		chat = {
			"Clouds don't blink, dear. Critters do.",
			"My windmill's down the path. Do mind the blades.",
			"There's a Cloud Mailbox just here, so don't carry a critter all the way down.",
			"Going on up to Hilltop? The pink clouds give way, so don't dawdle on them.",
		},
		motion = { arm = "Left", lift = 24, forward = 30, pace = 0.75 },
	},
	Spindle = {
		name = "Spindle",
		color = Color3.fromHex("C46A1E"),
		hello = "Mind the string! I'm Spindle. Every kite you see up here is mine.",
		greets = true,
		chat = {
			"Mine fly with the wind. If a tail flicks the other way, that's no kite of mine.",
			"Take a run-up. Some of these rooftops are a long way apart.",
			"There's a cave under the lower terrace. I didn't tell you that.",
		},
		motion = { arm = "Left", lift = 22, forward = 35, pace = 1.2 },
	},
	Marlow = {
		name = "Marlow",
		color = Color3.fromHex("3F8F78"),
		hello = "Oh, hey. I'm Marlow. This is where rainbows hang out to dry.",
		greets = true,
		chat = {
			"Stand still. Real still. Now watch for ripples.",
			"You can jump again in the air now. Works on every floor.",
			"Light bridges blink before they go. No rush.",
			"Best way down? Slide down the rainbow.",
		},
		motion = { arm = "Left", lift = 16, forward = 30, pace = 0.55 },
	},
	Thump = {
		name = "Thump",
		color = Color3.fromHex("7A5BB0"),
		hello = "BOOM! Ha, got you. I'm Thump! I keep the thunder up here.",
		greets = true,
		chat = {
			"Critters keep a steady beat. Decoys can't count.",
			"Gusts blow, then stop. Go when it's quiet!",
			"Land on a drum and it throws you to the next bit.",
			"Going home? Take the Lightning Bolt. Best slide in the sky!",
		},
		motion = { arm = "Right", lift = 26, forward = 30, pace = 1.35, hop = 0.12 },
	},
} :: { [string]: Npc }

function GuideConfig.isGuided(chapter: number): boolean
	return table.find(GuideConfig.Chapters, chapter) ~= nil
end

return GuideConfig
