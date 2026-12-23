-- Shared constants used by server and client.
local Config = {}

Config.GameName = "Bounce To The Clouds"

-- Jump assists (src/client/Movement/JumpAssist). Times are in seconds.
-- See docs/jump-measurements.md: the engine itself still accepts a jump for ~50 ms after the floor
-- is lost, so CoyoteTime is the total window measured from floor loss, not extra time on top.
Config.Movement = {
	-- A jump pressed this long after walking off an edge still fires.
	CoyoteTime = 0.12,
	-- A jump pressed this long before landing fires on landing.
	JumpBuffer = 0.15,
	-- Touch auto-jump (jumping when walking into an obstacle) is off: it fights obby precision.
	AutoJump = false,
}

-- Movement abilities (design-plan.md §4 "Movement tech"). One per layer, unlocked the first time you
-- land on that layer (src/server/Services/AbilityService) and saved. They work on every layer once
-- unlocked, and are off during Sky Spring launches and Home Cloud rides.
Config.Abilities = {
	-- Sprint (src/client/Movement/Sprint): run faster than the 16 studs/s walk. No stamina bar.
	-- Phones: a toggle button above the jump button. PC: hold Shift (shift lock is off).
	-- Gamepad: click the left stick to toggle. A toggled sprint switches off when you stop moving.
	Sprint = {
		Speed = 22,
		-- Unlocks the first time the player lands on this layer (Kite Cliffs).
		UnlockLayer = 2,
		-- A toggled sprint switches off after standing still this long, seconds.
		StopAfterIdle = 0.3,
	},
	-- Double jump (src/client/Movement/DoubleJump): press jump again in the air for one more jump as
	-- high as the first. Same button on every device. Comes back on landing.
	DoubleJump = {
		-- Unlocks the first time the player lands on this layer (Rainbow Rafters).
		UnlockLayer = 3,
		-- A second press sooner than this after leaving the ground doesn't count, seconds: a held or
		-- bouncing jump button would spend the double jump at once.
		MinAirTime = 0.12,
		-- Falling faster than this (studs a second, about 3 seconds of falling), it can't save you.
		MaxFallSpeed = 600,
	},
}

-- Prism bridges (layer 3; src/client/Movement/PrismBridges): beams of light that are solid part of
-- the time. Groups "A" and "B" take turns, on the server's clock, so everyone sees the same thing.
Config.PrismBridge = {
	-- One full cycle, seconds. B runs half a cycle behind A.
	Period = 5,
	-- Solid for this long from the start of its cycle.
	OnFor = 3.4,
	-- It flickers for this long before it goes out (still solid).
	Warn = 0.9,
}

-- World layout. The plan stacks the layers in one shared column above the hub, ~1,024 studs apart,
-- so a player never has two layers streamed in at once (design-plan.md §8).
-- Layer 1 (Meadow Hills) is the exception: it starts at ground level next to the hub, so a new
-- player can walk to it in the first minute (§3). Its islands sit 100, 300 and 500 studs up. Layer 2
-- and up sit at (n - 1) * LayerSpacing and are reached with the Sky Spring.
Config.World = {
	LayerSpacing = 1024,
	Layers = {
		-- bounce: the Bounce needed to reach the layer with its Sky Spring (design-plan.md §3).
		{ name = "Meadow Hills", baseY = 0, bounce = 0 },
		{ name = "Kite Cliffs", baseY = 1024, bounce = 1000 },
		{ name = "Rainbow Rafters", baseY = 2048, bounce = 5000 },
		{ name = "Thunder Shelf", baseY = 3072, bounce = 22000 },
	},
}

-- Sky Spring launches and Home Cloud rides (src/server/Services/SkySpringService). design-plan.md §4.
Config.SkySpring = {
	-- Length of the scripted launch flight, seconds.
	FlightSeconds = 2.6,
	-- A short launch also drops ~300 studs onto the fall-short cloud, so it gets longer.
	ShortFlightSeconds = 3.4,
	-- A launch first leans over into its layer's column of open sky, then goes straight up it, so a pad
	-- can stand anywhere on the plaza. LeanHeight is how far up it has got there, studs: below the
	-- lowest thing over the plaza (layer 2's fall-short cloud, 702 up). Every new layer must keep the
	-- columns of the layers above it open; Column is for layers without one of their own.
	LeanHeight = 600,
	Columns = {
		[2] = Vector3.new(-18, 0, 0),
		[3] = Vector3.new(-30, 0, 0),
	},
	Column = Vector3.new(-32, 0, 24),
	-- A full launch peaks this far above the landing ledge, then settles onto it, studs.
	PeakAboveLedge = 12,
	-- Below the threshold the launch peaks short of the ledge. How far short (studs, measured at the
	-- feet) goes from ShortfallMax at Bounce 0 to ShortfallMin just under the threshold, on a log
	-- scale: gap = Min + (Max - Min) * (1 - log10(1 + Bounce) / log10(1 + threshold)).
	ShortfallMax = 300,
	ShortfallMin = 10,
	-- The fall-short cloud sits this far below the lowest possible short peak.
	ShortfallCloudBelow = 20,
	-- Standing this close above a pad or cloud (root height over its top) counts as standing on it.
	PadHeight = 6,
	-- After a flight or ride ends, the same player can't start another for this long, seconds.
	Cooldown = 2,
	-- The server accepts an arrival within this distance of the flight's target, studs.
	ArrivalTolerance = 12,
	-- ...and waits this long for a laggy character to get there before turning it down, seconds.
	ArrivalCatchUp = 1.5,
	-- A flight that hasn't reported its arrival this long after it should have ended is checked anyway.
	-- Generous, because a streaming pause on the player's device holds the flight back.
	ArrivalGrace = 4,
	-- After the client reports an arrival, wait up to this long for the character's replicated
	-- position to reach the target before judging it, seconds.
	SettleSeconds = 0.6,
	-- Wait at most this long for the destination to stream in before launching, seconds.
	StreamTimeout = 5,
	-- Home Cloud ride down to the plaza, seconds (the plan says 5 or less).
	HomeRideSeconds = 4,
	-- A fall off a sky layer lands on its return cloud, which carries you back up to the landing
	-- ledge in this long: under the layer to a point ReturnApproachOffset studs south of the ledge,
	-- up to ReturnPeakAbove over it, then onto it.
	ReturnRideSeconds = 3.5,
	ReturnApproachOffset = 14,
	ReturnPeakAbove = 8,
	-- Where Home Cloud rides land: a ground point on the plaza.
	HomeArrival = Vector3.new(0, 0, 14),
	-- Anti-exploit: a player more than this far above their highest unlocked layer's base, outside a
	-- flight or ride, is sent back to the plaza (design-plan.md §8 says ~30). Layer 1's Hilltop
	-- island is 500 up with a 24-stud hill and a pavilion on it, and the Springboard will bounce
	-- players, so this is generous. Tune later.
	HeightCeiling = 650,
	-- How often the server runs the pad, cloud and height checks, per second.
	CheckRate = 8,
}

-- Carrying critters and the drop rule (src/server/Services/CarryService). design-plan.md §4.
Config.Carry = {
	-- How often the server checks each carrying player's position against the zones, per second.
	CheckRate = 8,
	-- Outside every RouteZone and the hub SafeZone for this long drops the critter.
	OffRouteGrace = 0.4,
	-- More than this many studs below the layer's base drops it (fell out of the world).
	FallBelowFloor = 10,
	-- Default length of a drop-immunity window (for launches and teleports), seconds.
	DropImmuneSeconds = 1.5,
	-- The server rejects a grab from farther away than this, studs.
	GrabRange = 10,
	-- A delivered critter reappears at its spawn after this long. A dropped one returns at once.
	RespawnAfterDeliverSeconds = 2,
	-- How high above a nest plot still counts as being on it, studs.
	PlotHeight = 12,
	-- A CatchCloud only catches players who fell into it from above: the last floor they stood on
	-- must be higher than (the volume's top - CatchGroundClearance). Floors lower than that are the
	-- ground under the cloud, so walking (or jumping) on the ground through it is safe.
	CatchGroundClearance = 2.3,
	-- The raycast that finds the floor under a player reaches this far below their feet, studs.
	FloorProbe = 1.5,
	-- Instant deposit boxes (layout B): standing this close to one (horizontally, studs, from its
	-- middle) while carrying banks the critter, as long as you're within DepositHeight of its base.
	-- Its prompt works from the same distance.
	DepositRange = 7,
	DepositHeight = 9,
}

-- The cloud lake's springy clouds and the Hill Slide (src/client/Movement/Bouncers). The arcs are
-- worked out on each player's device from the cloud's HopTo / HopUp attributes (GrayboxBuilder).
Config.Bouncers = {
	-- A cloud doesn't toss you again for this long after a toss, seconds.
	Cooldown = 0.3,
	-- The Hill Slide pushes you down it at the slide's SlideSpeed attribute; leaving it, you keep
	-- this share of that speed.
	SlideExitKeep = 0.6,
	-- Played on the bounce clouds' long hops (a Roblox built-in stand-in).
	HopSound = { Id = "rbxasset://sounds/action_jump.mp3", Volume = 0.6, Pitch = 0.75 },
}

-- The Summit's pink clouds on floor 1 (src/client/Movement/PuffStones): stand on one and it gives way.
-- On each player's own device, so nobody can drop somebody else.
Config.PuffStones = {
	-- It holds you this long, flickering for the last `Warn` seconds.
	Hold = 1.2,
	Warn = 0.6,
	-- And is back after this long.
	Back = 2.5,
}

-- The critter hunt (src/server/Services/HuntService, src/shared/CritterRoll): critters hide at
-- their spawns disguised as clouds among decoy clouds, and burst to reveal their size and mutation
-- when poked. In Studio, set the Workspace attribute HuntForce (e.g. "Giant Rainbow",
-- "Big surprise", "Tiny none") to re-roll every critter that's out with those values.
Config.Hunt = {
	-- Size roll, Tiny Small Big Huge Giant Massive Colossal Titanic, as weights (design-plan.md:
	-- 50/30/14/5/1; Massive/Colossal/Titanic added 2026-12-18, each about 1/5 as likely as the last).
	-- One entry per CritterRoll.SIZES.
	SizeWeights = { 50, 30, 14, 5, 1, 0.2, 0.04, 0.008 },
	-- Mutation roll, checked in this order. Chances are per catch (design-plan.md).
	MutationOdds = {
		{ name = "Galaxy", chance = 0.001 },
		{ name = "Rainbow", chance = 0.005 },
		{ name = "Stormy", chance = 0.02 },
		{ name = "Sunny", chance = 0.04 },
	},
	-- Odds by zone (design-plan.md §4 "Odds by zone", v0.5.1). A spawn marker's Zone attribute
	-- (Loop, Spur or Summit, set by the map builder) picks the row; a marker with no Zone uses the
	-- Loop's. SizeWeights are Tiny .. Titanic. MutationLuck multiplies MutationOdds. Decoys is the
	-- number of decoy clouds per spawn.
	Zones = {
		Loop = { SizeWeights = { 50, 30, 14, 5, 1, 0.2, 0.04, 0.008 }, MutationLuck = 1, Decoys = 3, Feathers = 1 },
		Spur = { SizeWeights = { 35, 32, 20, 10, 3, 0.6, 0.12, 0.024 }, MutationLuck = 2, Decoys = 3, Feathers = 2 },
		Summit = { SizeWeights = { 25, 30, 25, 14, 6, 1.2, 0.24, 0.05 }, MutationLuck = 3, Decoys = 2, Feathers = 3 },
	},
	-- Which species a spawn rolls: the odds of each rarity by zone, in percent. Species of the same
	-- rarity on the floor (src/shared/Species) share its odds; a rarity the floor lacks is skipped.
	RarityWeights = {
		Loop = { Common = 70, Uncommon = 20, Rare = 8, Epic = 2 },
		Spur = { Common = 55, Uncommon = 27, Rare = 13, Epic = 5 },
		Summit = { Common = 40, Uncommon = 32, Rare = 19, Epic = 9 },
	},
	-- Zone order, easiest first. A stray rolls one zone up from where it hides.
	ZoneOrder = { "Loop", "Spur", "Summit" },
	-- Stray critters (src/server/Services/StrayService, design-plan.md §4 "Stray critters"): rare
	-- critters that wander onto a stray nook mid-course. In Studio, set the Workspace attribute
	-- StrayForce to a zone name ("Loop", "Spur", "Summit") to put one out now.
	Strays = {
		-- Each layer rolls for a stray this often, seconds, and one appears on this fraction of rolls.
		RollSeconds = 180,
		Chance = 0.5,
		-- A stray nobody catches leaves after this long, seconds.
		StaySeconds = 90,
		-- A Summit stray (already at the best zone's odds) gets this much extra mutation luck on top.
		TopZoneLuckBoost = 1.5,
		-- The light column over a nook with a stray, studs.
		ColumnHeight = 60,
	},
	-- The disguise cloud's size hints at the critter's size. Each bucket covers these size tiers;
	-- a size in two buckets picks one at random. scale is the cloud's size.
	BucketOrder = { "small", "medium", "large" },
	Buckets = {
		small = { sizes = { 1, 2 }, scale = 0.75 },
		medium = { sizes = { 2, 3, 4 }, scale = 1.05 },
		-- large clouds are big enough to stand out from across the ledge. Massive, Colossal and
		-- Titanic hide in large clouds too: the cloud can't hint at 184 studs without giving it away.
		large = { sizes = { 4, 5, 6, 7, 8 }, scale = 3.2 },
	},
	-- Chance the cloud undersells it: shown one bucket down, so the reveal lands one size above
	-- the bucket ("Bigger than it looked!"). Only Big (shown small) and Giant (shown medium) can.
	SurpriseChance = 0.03,
	-- Each cloud's size wobbles by up to this fraction, so buckets don't read as exact.
	CloudJitter = 0.08,
	-- Catches of this size or above (or any mutation, or a surprise) get the big callout.
	RareSizeFrom = 4,
	-- How far the decoys round a spawn spread, studs. (How many: Zones above.)
	DecoyRadius = 7,
	-- With no room that close (a large critter takes most of it), a decoy goes up to this far out,
	-- clear of solid scenery.
	DecoyFarRadius = 13,
	-- The real critter stays this close to its spawn point, studs (inside the grab range).
	CritterRadius = 4.5,
	-- Gap kept between any two clouds' edges, studs. Spawns sharing a ledge share its room, so a
	-- crowded ledge can get fewer decoys.
	MinSpacing = 1,
	-- Chance a cloud is a floating wisp rather than a lump on the ground.
	WispChance = 0.35,
	-- At a hiding spot that suits other things (Islands.hideSpots `kinds`, src/shared/HidingSpots),
	-- the chance it's still a cloud, by layer. Spots with no kinds are always clouds.
	CloudChance = { 0.4, 0.15, 0.15, 0.25 },
	-- What colour a layer's hiding clouds are; white where it doesn't say. Floor 4's are thunderclouds.
	CloudColors = { [4] = Color3.fromRGB(116, 104, 150) },
	-- Floor 4: everything a critter could hide in crackles now and then. The critter's own one keeps a
	-- beat, a crackle every `Beat` seconds; decoys crackle at random, `Stray` seconds apart.
	Crackle = {
		Layers = { [4] = true },
		Beat = 1.5,
		Stray = NumberRange.new(1.4, 6),
		Color = Color3.fromRGB(124, 245, 210),
	},
	-- Which tells the real critter can show (one per spawn): a twitching nub on top, little feet
	-- poking out, or z's floating up. Decoys show none. These are for clouds; every other hiding
	-- spot has a peek of its own (src/shared/HidingSpots).
	Tells = { "Nub", "Feet", "Zzz" },
	-- A mutated critter's cloud glints now and then, so a sharp eye can spot a rare one.
	MutationShimmer = true,
	-- Prompt range for every cloud, real or decoy, studs.
	PokeRange = 8,
	-- Poking a decoy: it puffs away and reforms elsewhere after this long, and the player can't
	-- poke again for WrongPokeCooldown seconds.
	DecoyReformSeconds = 6,
	WrongPokeCooldown = 1,
	-- The carried critter is this fraction of its true size (a Giant still rides about 14 studs
	-- tall; carried parts have CanQuery off, so they never push the camera in).
	CarryScale = 0.6,
	-- The carried critter's size scale never goes past this (Titanic is 64: ~110 studs on your
	-- head at CarryScale). math.huge = no cap, as big as it is.
	CarryMaxScale = math.huge,
	-- Placeholder sounds from Roblox's built-in content. Swap for Creator Store sounds.
	Sounds = {
		Poof = { id = "rbxasset://sounds/impact_water.mp3", volume = 0.35, pitch = 1.6 },
		Tick = { id = "rbxasset://sounds/volume_slider.ogg", volume = 0.6, pitch = 1 },
		Land = { id = "rbxasset://sounds/action_jump_land.mp3", volume = 0.8, pitch = 1.3 },
		Rare = { id = "rbxasset://sounds/impact_explosion_03.mp3", volume = 0.25, pitch = 1.8 },
	},
}

-- The catch reveal (src/client/Critters/CatchReveal, src/shared/RevealPlan, docs/catch-reveal.md):
-- the critter comes out Tiny and shakes its way up one size at a time, sometimes faking out,
-- then a mutation gets its own finale. All times are seconds. Studio: set the Workspace attribute
-- HuntForce (e.g. "Giant Galaxy") to test a result, or the player attribute DevRevealPreview
-- (e.g. "Huge Stormy") to play a reveal in front of you without catching anything.
Config.Reveal = {
	-- Cloud burst before the critter shows, then its pop out at Tiny.
	Burst = 0.3,
	Appear = 0.28,
	-- How long it shakes when trying to grow out of size i (Tiny .. Colossal), +- jitter.
	-- The hold is the suspense: long enough to lean in, short enough not to drag.
	Hold = { 0.45, 0.55, 0.7, 0.85, 1.0, 1.1, 1.2 },
	HoldJitter = 0.1,
	-- Chance of a fake-out (a shake that fizzles) before each real pop out of size i, and the most
	-- fake-outs in one reveal. Fake-outs only happen when there is a real pop still to come.
	FakeOutChance = { 0.15, 0.25, 0.35, 0.45, 0.25, 0.2, 0.15 },
	MaxFakeOuts = 2,
	-- Pops into this size and up (Huge and bigger) are the big moments: longer hold, camera push,
	-- the sound cuts out just before the pop, screen shake on landing.
	DramaFrom = 4,
	DramaHoldExtra = 0.25,
	Silence = 0.25,
	-- The pop (squash, overshoot, settle), a fizzle, and the pause between two charges.
	Pop = 0.32,
	Fizzle = 0.32,
	Gap = 0.12,
	-- Final size held with its name up, before the mutation (or the hop onto the head).
	LandHold = 0.45,
	-- Mutation finale: a beat of quiet, the effect (length per mutation), then the name held up.
	MutationPause = 0.3,
	MutationLength = { Sunny = 0.9, Stormy = 1.1, Rainbow = 1.2, Galaxy = 1.7 },
	MutationHold = 0.9,
	-- A mutated catch then stays on show, turning (radians a second) with the screen edges dimmed,
	-- until the player clicks or taps (Connor, 2026-12-18). Clicks in the first
	-- ShowcaseMinSeconds don't count, so a skip tap can't dismiss it by accident.
	ShowcaseSpin = 0.9,
	ShowcaseMinSeconds = 0.6,
	-- Hop onto the head.
	Fly = 0.35,
	-- After this many reveals in a session, a tap jumps to the result. 0 = always skippable.
	SkipAfter = 3,
	-- Pop pitch climbs a scale: semitones above the base note for the size reached (major
	-- pentatonic, so every climb sounds like it's going somewhere).
	Notes = { 0, 2, 4, 7, 9, 12, 16, 24 },
	-- Camera field of view change during drama charges (pushes in).
	DramaFovPush = -7,
	-- The reveal camera frames the critter from the side of where the player was looking
	-- (SideAngle degrees round, Pitch degrees above), so the avatar isn't in the way. Fill is the
	-- share of screen height the critter takes; LookAbove (x its height) aims above its middle so
	-- it sits low, clear of the labels. Smooth is how quickly it follows each pop.
	Camera = {
		Enabled = true,
		SideAngle = 40,
		Pitch = 12,
		Fill = 0.42,
		LookAbove = 0.3,
		MinDistance = 7,
		Smooth = 7,
	},
	-- Sounds. Each slot's file is in project files art/audio/reveal/upload/ (the synthesised set:
	-- Connor preferred it to the ElevenLabs takes, 2026-12-18; those are kept in
	-- elevenlabs-processed/). Upload them, then paste each rbxassetid:// over the id and set pitch
	-- to 1. Until then, rbxasset:// ids are Roblox built-in
	-- stand-ins, and an empty id plays nothing (or the fallback noted).
	Sounds = {
		-- reveal_burst.wav (Cloud and Thunder families)
		Burst = { id = "rbxasset://sounds/impact_water.mp3", volume = 0.45, pitch = 1.4 },
		-- per-family bursts (no synth file yet; ElevenLabs kite/splash takes in
		-- elevenlabs-processed/); empty falls back to Burst
		BurstKite = { id = "", volume = 0.6, pitch = 1 },
		BurstDrizzle = { id = "", volume = 0.6, pitch = 1 },
		-- reveal_charge_loop.wav (seamless loop; the game raises its pitch as the shake builds)
		Charge = { id = "rbxasset://sounds/action_falling.mp3", volume = 0.35, pitch = 1, loop = true },
		-- a riser that swells and cuts dead at RiserPeak seconds, timed to land on the end of big charges
		-- (no synth file yet; elevenlabs-processed/reveal_riser.wav); empty = silence
		Riser = { id = "", volume = 0.7, pitch = 1 },
		-- reveal_pop.wav (pitched up the scale per size)
		Pop = { id = "rbxasset://sounds/volume_slider.ogg", volume = 0.8, pitch = 0.9 },
		-- reveal_fizzle.wav
		Fizzle = { id = "rbxasset://sounds/impact_water.mp3", volume = 0.3, pitch = 0.7 },
		-- reveal_land.wav
		Land = { id = "rbxasset://sounds/action_jump_land.mp3", volume = 0.8, pitch = 1.3 },
		-- reveal_boom.wav (pops into Huge, Giant)
		Boom = { id = "rbxasset://sounds/impact_explosion_03.mp3", volume = 0.5, pitch = 0.8 },
		-- pops into Massive and up (no synth file yet); empty falls back to Boom
		BigBoom = { id = "", volume = 0.7, pitch = 1 },
		-- reveal_surprise.wav
		Surprise = { id = "rbxasset://sounds/impact_explosion_03.mp3", volume = 0.25, pitch = 1.8 },
		-- reveal_sunny.wav, reveal_stormy.wav, reveal_rainbow.wav, reveal_galaxy.wav (its hit is
		-- 1.05 s in, on the Galaxy implosion)
		Sunny = { id = "rbxasset://sounds/volume_slider.ogg", volume = 0.8, pitch = 1.5 },
		Stormy = { id = "rbxasset://sounds/impact_explosion_03.mp3", volume = 0.5, pitch = 1.1 },
		Rainbow = { id = "rbxasset://sounds/volume_slider.ogg", volume = 0.8, pitch = 1.2 },
		Galaxy = { id = "rbxasset://sounds/impact_explosion_03.mp3", volume = 0.45, pitch = 0.5 },
	},
	-- Burst sound by family (Species); others use Burst.
	BurstByFamily = { Kite = "BurstKite", Drizzle = "BurstDrizzle" },
	-- Where reveal_riser.wav cuts off, seconds.
	RiserPeak = 1.42,
}

-- A hiding spot bursting (src/client/Critters/CatchBurst, docs/catch-burst.md). Sizes, speeds and
-- distances are for a cloud of scale 1 and grow with it.
Config.Burst = {
	-- Sources: project files art/vfx/catch-burst/. An empty id, or one that won't load, uses
	-- Fallback.
	Textures = {
		Puff = "rbxassetid://102666115991267",
		Ring = "rbxassetid://130519624062994",
		Glow = "rbxassetid://115590185600469",
		Streak = "rbxassetid://101127630498418",
		Drop = "rbxassetid://139175476287270",
		Straw = "rbxassetid://121186001490509",
		Cloth = "rbxassetid://80125420579999",
		Petal = "rbxassetid://86016712138802",
		Leaf = "rbxassetid://93561573193987",
	},
	Fallback = {
		Puff = "rbxasset://textures/particles/smoke_main.dds",
		Ring = "rbxasset://textures/particles/explosion01_shockwave_main.dds",
		Cloth = "rbxassetid://86016712138802", -- the petal
	},
	FallbackOther = "rbxasset://textures/particles/sparkles_main.dds",
	-- Nobody sees a burst further off than this, studs from the camera; past Near it's puffs only.
	Range = 260,
	Near = 90,
	-- Puffs and bits thrown out by the critter's own hiding spot, and by an empty one.
	Puffs = { Caught = 12, Empty = 7 },
	-- Degrees above level that they fly, low and high ones in turn.
	PuffPitch = { Min = 8, Max = 38 },
	BitsShare = { Caught = 1, Empty = 0.4 },
	Sparks = 12,
	SparkColor = Color3.fromHex("FFF1B8"),
	-- What flies out, by HidingSpots `bits`. colors: one emitter each. fall: studs/s2 down
	-- (negative floats up). along: point the way it flies. puffs: use the spot's own colour.
	Bits = {
		Petals = {
			texture = "Petal",
			count = 14,
			size = 0.65,
			life = 1.3,
			speed = 13,
			fall = 9,
			colors = { "FF9DBD", "FFF6EC" },
		},
		Spores = { texture = "Puff", count = 16, size = 0.4, life = 1.2, speed = 9, fall = -2, colors = { "B99AF5" } },
		Straw = {
			texture = "Straw",
			count = 16,
			size = 1.1,
			life = 0.95,
			speed = 16,
			fall = 26,
			colors = { "F3D489", "E0B75F" },
		},
		Scraps = {
			texture = "Cloth",
			count = 12,
			size = 0.8,
			life = 1.2,
			speed = 14,
			fall = 12,
			colors = { "puff", "FFF7EC" },
		},
		Leaves = {
			texture = "Leaf",
			count = 14,
			size = 0.65,
			life = 1.2,
			speed = 13,
			fall = 11,
			colors = { "8CC58A", "C5E3A0" },
		},
		Drops = {
			texture = "Drop",
			count = 18,
			size = 0.75,
			life = 0.8,
			speed = 17,
			fall = 40,
			colors = { "8FD3F7" },
			along = true,
		},
		Sparks = {
			texture = "Puff",
			count = 18,
			size = 0.35,
			life = 0.7,
			speed = 20,
			fall = 16,
			colors = { "7CF5D2", "E9FFF8" },
		},
		-- clouds
		Wisps = { texture = "Puff", count = 10, size = 0.45, life = 0.9, speed = 19, fall = -1, colors = { "puff" } },
	},
}

-- Sky Showers (src/server/Services/SkyShowerService, src/client/Visuals/SkyShower, docs/sky-playground.md;
-- design-plan.md §6): every few minutes shooting stars land on the hunt islands, and each one is a
-- mutated critter hiding in a golden cloud. First to poke it gets it. In Studio, set the Workspace
-- attribute ShowerNow to true to start one at once (it clears itself).
Config.SkyShower = {
	-- Seconds from the server starting to the first shower, then between showers.
	FirstDelay = 75,
	Interval = 300,
	-- The "a Sky Shower is coming" banner shows this long before the first star falls.
	WarnSeconds = 8,
	-- Stars per shower, the seconds between them, and how long one takes to fall.
	Stars = 3,
	StarGap = 1.5,
	FallSeconds = 3,
	-- A star nobody catches fades after this long on the ground, seconds.
	StaySeconds = 150,
	-- Where a star lands, by zone. Zones whose climb isn't built yet get none (SkyShowerService).
	ZoneWeights = { Loop = 30, Spur = 40, Summit = 30 },
	-- Every star critter has a mutation. These are weights. Its size and species roll at the Summit's
	-- odds wherever it lands.
	MutationWeights = { Sunny = 70, Stormy = 25, Rainbow = 4.75, Galaxy = 0.25 },
	RollZone = "Summit",
	-- The light beam over a landed star, studs tall.
	BeamHeight = 260,
	CloudColor = Color3.fromRGB(255, 219, 120),
}

-- Golden feathers hidden round the islands (src/shared/PlaygroundConfig lists them,
-- src/server/Services/FeatherService). Each player finds each one once.
Config.GoldenFeathers = {
	-- How often the server checks who is touching one, per second, and how close counts, studs.
	CheckRate = 6,
	Range = 6,
	-- Feathers (the currency) for each one found, and the bonus for finding all of a floor's.
	Reward = 1,
	SetReward = 10,
	-- The pickup cutscene (src/client/Visuals/FeatherCutscene, docs/feather-cutscene.md). Seconds:
	-- the feather spirals up over your head (Rise), bursts, is held up (Hold, or SetHold for a floor's
	-- last one), then flies to the Feathers counter as the camera goes back (CameraOut).
	Cutscene = {
		Rise = 0.55,
		CameraIn = 0.4,
		Hold = 0.8,
		SetHold = 1.8,
		CameraOut = 0.3,
		Bank = 0.45,
		-- A press skips to the end, once this much has played.
		SkipAfter = 0.35,
		-- Where the feather is held, studs over the root, and how big (1 = as it stands in the world).
		Apex = 5.6,
		HeldScale = 1.15,
		-- The camera: studs from you, degrees above level, zoom at the burst (degrees of view).
		Distance = 13,
		Pitch = 2,
		Punch = 7,
	},
	-- Sources: project files art/audio/feather/upload/. An empty id plays the same moment on the
	-- training chime instead.
	Sounds = {
		Grab = { id = "rbxassetid://108257741687691", volume = 0.6 }, -- feather_grab.wav
		Rise = { id = "rbxassetid://96803245375761", volume = 0.5 }, -- feather_rise.wav, as long as Cutscene.Rise
		Reveal = { id = "rbxassetid://140136014410232", volume = 0.7 }, -- feather_reveal.wav
		Set = { id = "rbxassetid://76345895955169", volume = 0.8 }, -- feather_set.wav
		Bank = { id = "rbxassetid://74627047239478", volume = 0.5 }, -- feather_bank.wav
	},
}

-- Checkpoints on the courses (src/server/Services/CheckpointService, design-plan.md §4 Zones):
-- standing on a spawn ledge or rest pad sets your checkpoint; a fall into the layer's catch cloud
-- puts you back on it. Walking back onto the hub ground (or a Home Cloud ride, or the Plot button)
-- clears it.
Config.Checkpoints = {
	-- How often the server checks floors and falls, per second.
	CheckRate = 8,
	-- Drop immunity after a checkpoint return, seconds.
	ReturnImmuneSeconds = 1,
	-- Pause between landing in the catch cloud and the return, seconds, so the fall reads.
	ReturnDelay = 0.25,
}

-- The Plot button in the top HUD (src/server/Services/PlotTeleportService, src/client/Ui/TeleportButtons):
-- a teleport home to your nest plot, carried critter included. It only works on safe ground (a
-- SafeZone that counts for you: the hub ground, a sky layer's landing ledge, bridge and Home deck)
-- or during a Home Cloud ride; it's greyed out on the courses.
Config.PlotTeleport = {
	-- How often the server re-checks who may use it (the PlotReady attribute), per second.
	CheckRate = 5,
	-- Seconds between two uses by the same player.
	Cooldown = 3,
	-- The drop rule is skipped this long after the teleport, seconds.
	DropImmuneSeconds = 2,
}

-- The Spawn button in the top HUD, beside Plot (src/server/Services/SpawnTeleportService,
-- src/client/Ui/TeleportButtons): a retreat to the start of the floor you're on. Layer 1's start
-- pad by the hub, or a sky layer's landing ledge. It works anywhere on that floor, mid-course too,
-- but not during a launch or a cloud ride, and it's locked while you carry a critter (the Drop
-- button lets go of one). Using it clears your course checkpoint.
Config.SpawnTeleport = {
	-- How often the server re-checks who may use it (the SpawnReady attribute), per second.
	CheckRate = 5,
	-- Seconds between two uses by the same player.
	Cooldown = 3,
	-- The drop rule is skipped this long after the teleport, seconds.
	DropImmuneSeconds = 2,
	-- You're on a layer from this far below its base up (so a sky layer's return cloud, 50 below
	-- its landing ledge, counts, but the fall-short cloud, ~300 below, doesn't), studs.
	FloorMargin = 100,
}

-- The hub ground and the cloud floor round it (src/server/Dev/HubGround builds them,
-- src/server/Services/CloudEdgeService). Solid ground is a round disc round the spawn; everything
-- else at ground level is a puffy cloud floor. For now an invisible wall stops players walking out
-- onto the clouds, and anyone who lands out there (a fall off an island) is sent back to the plaza.
Config.HubGround = {
	-- The solid ground disc round the spawn, studs. Holds the plaza, the plot ring and pens (to ~195),
	-- the Loop's start (~200) and the safe path's landing (~232).
	Radius = 260,
	-- The invisible wall: a ring this far out, this tall, made of this many segments.
	WallRadius = 257,
	WallHeight = 40,
	WallSegments = 96,
	-- Top of the cloud floor (the old Baseplate) outside the disc, studs. Just under the ground.
	CloudFloorTop = -0.5,
	-- Someone standing on the clouds outside the wall, below this height, for this long, is sent
	-- back to the plaza. (A fall into a catch cloud with a course checkpoint is handled first.)
	RescueBelowY = 20,
	RescueDelay = 1.5,
	CheckRate = 4,
}

-- The showcase pen beside each nest plot (src/server/Services/PenService, src/client/Ui/CritterMenu):
-- a fenced yard where a player shows off a few of the critters they've delivered. The critters
-- wander, nap and can be petted (CritterMotion). The owner picks which ones in the Critters menu
-- (the "Critters" button on the left of the screen).
--
-- Pen tiers: each player has a pen tier (saved as data.penTier, 1 for everyone for now). The tier
-- sets the pen's size, look and how many critters it shows. Upgrades will raise it later (not built
-- yet); until then, Studio's Workspace attribute PenTier sets every player's tier for testing.
--
-- Room around a pen: it sits BackShift studs behind the plot's centre line, so tier 1 (32 deep)
-- reaches 3 studs toward the plaza past the plot's front edge and 9 past its back edge. With the
-- graybox ring (radius 150), a pen deeper than 2 * (20 - BackShift) = 34 leaves the hub SafeZone
-- (170 from the plaza centre) at its back corners, and one wider than about 48 comes within 4 studs
-- of the next plot. Bigger tiers need the hub SafeZone (GrayboxBuilder) widened first.
Config.Pen = {
	Tiers = {
		{
			Name = "Showcase Pen",
			-- How many critters the pen shows.
			Slots = 4,
			-- Inside of the fence (width along the plot's side, depth front to back), studs.
			Size = Vector2.new(32, 32),
			FenceHeight = 3,
			Look = {
				Floor = Color3.fromRGB(150, 205, 120),
				FloorMaterial = Enum.Material.SmoothPlastic,
				Fence = Color3.fromRGB(245, 240, 228),
				Sign = Color3.fromRGB(120, 84, 52),
				-- Studs between fence posts.
				PostSpacing = 4,
			},
		},
		{
			-- PLACEHOLDER so the tier switch can be tested: real numbers come with the upgrade design.
			Name = "Big Pen",
			Slots = 6,
			Size = Vector2.new(36, 32),
			FenceHeight = 3.5,
			Look = {
				Floor = Color3.fromRGB(128, 196, 110),
				FloorMaterial = Enum.Material.Grass,
				Fence = Color3.fromRGB(176, 128, 82),
				Sign = Color3.fromRGB(96, 64, 40),
				PostSpacing = 3,
			},
		},
	},
	-- The tier of an empty plot's pen, and of every player until upgrades exist.
	BaseTier = 1,
	-- Gap between the plot's right-hand edge (facing the plaza) and the fence, studs.
	Gap = 1,
	-- How far the pen's centre sits behind the plot's centre (away from the plaza), studs. Keeps
	-- plot 1's pen clear of layer 1's catch clouds (they start at z -171) and inside the hub SafeZone.
	BackShift = 3,
	-- Critters in the pen are shown at this share of their true size (Connor, 2026-12-18: half).
	-- A Giant (8) stands 4x, a Titanic (64) 32x: ~90 studs, towering over the fence on purpose.
	DisplayScale = 0.5,
	-- ...and never above this scale. math.huge = no cap.
	MaxDisplayScale = math.huge,
	-- A critter whose reach is up to this many times its cell's room is shrunk to fit and wanders;
	-- a bigger one keeps its size, stands still in the middle of its cell and can be walked through.
	FitShrinkUpTo = 1.5,
	-- Extra room each pen critter keeps from the fence and its neighbours, as a share of its size:
	-- Fluffkin's crawl leans its body forward and Ribboneel lies flat, past their standing outline.
	-- 1.3 measured in Studio (2026-12-08) keeps every species inside at the 2.5 cap.
	PoseRoom = 1.3,
	-- A newly delivered critter takes an empty slot by itself, so a new player's pen fills up.
	AutoFill = true,
	-- Seconds between two changes by the same player (the server ignores faster ones).
	ChangeCooldown = 0.25,
}

-- The pen tier's settings, for a tier number that may be out of range (clamped to the table).
function Config.penTier(tier: number?): typeof(Config.Pen.Tiers[1])
	local tiers = Config.Pen.Tiers
	local n = math.clamp(math.floor(tonumber(tier) or Config.Pen.BaseTier), 1, #tiers)
	return tiers[n]
end

-- How many critters a pen holds: the tier's slots plus those bought in the Shop (data.penExtra).
function Config.penSlots(tier: number?, extra: number?): number
	return Config.penTier(tier).Slots + math.max(0, math.floor(tonumber(extra) or 0))
end

-- Coins income (src/shared/Income, src/server/Services/EconomyService). design-plan.md §4.
-- A critter earns  FloorBase[its home floor] x Rarity x Size x Mutation  Coins per second, while
-- its owner is in the game. Only critters in the owner's pen earn (EarnFrom = "Pen"); "All"
-- makes every owned critter earn. All numbers are first guesses, to tune in playtests.
Config.Economy = {
	-- Seconds between payouts. Income is added as whole Coins; the fraction carries over.
	TickSeconds = 1,
	-- "Pen": only the critters in the pen earn. "All": every critter the player owns.
	EarnFrom = "Pen",
	-- Coins/sec of a Tiny, unmutated Common from each floor (Species.FLOORS layer). x50 a floor
	-- (Connor, 2026-12-14: endgame balances in the quintillions), so layer 1 stays small and
	-- readable and layer 8 reaches Qa-Qi. Prices (design-plan.md §4 springboards) scale with it.
	-- Past the list, the last value x FloorGrowth per extra floor.
	-- Coins are plain doubles: exact to ~9e15, then ~16 significant digits, which is plenty for a
	-- displayed "12.4Qi". They overflow only past ~1e308.
	FloorBase = { 1, 50, 2_500, 125_000, 6.25e6, 3.125e8, 1.5625e10, 7.8125e11 },
	FloorGrowth = 50,
	-- Widened 2026-12-14 (Connor) so a good catch is worth much more.
	Rarity = { Common = 1, Uncommon = 2.5, Rare = 6, Epic = 15, Legendary = 40, Secret = 100 },
	-- By size index (CritterRoll.SIZES: Tiny, Small, Big, Huge, Giant, Massive, Colossal, Titanic).
	-- Widened 2026-12-14 (Connor); Massive/Colossal/Titanic (2026-12-18) double from Giant.
	Size = { 1, 2, 3.5, 6, 12, 25, 50, 100 },
	-- By mutation name; no mutation is x1. Widened 2026-12-14 (Connor).
	Mutation = { Sunny = 3, Stormy = 5, Rainbow = 25, Galaxy = 100 },
	-- Multiplies every player's income (a 2x Coins pass or event will set its own on top).
	GlobalMultiplier = 1,
}

-- Selling and combining critters (src/shared/CritterTrade, src/server/Services/TradeService,
-- docs/sell-combine.md). First guesses, to tune in playtests.
Config.Trade = {
	-- A critter sells for this many seconds of what it would earn in the pen (whole Coins).
	SellSeconds = 60,
	-- How many identical critters (species, size, mutation) one combine uses.
	CombineCount = 3,
	-- Chance that a combine works, by the size put in (Tiny .. Colossal). A fail keeps one of the
	-- critters. Titanic is the biggest, so it has no entry. Keep each chance under CombineCount x
	-- Economy.Size[i] / Economy.Size[i + 1], or combining to sell beats selling.
	CombineChance = { 0.9, 0.75, 0.6, 0.45, 0.35, 0.25, 0.15 },
	-- How long the critters shake before the menu shows how it went.
	ChargeSeconds = 1.1,
}

-- Saving player data (PlayerData): one DataStore entry per player (design-plan.md §8 "Saving").
Config.Save = {
	-- The DataStore name. Studio playtests use their own store, so test saves never touch real
	-- players' data. Bump the "v1" only to start every player over (a wipe).
	StoreName = "PlayerData_v1",
	StudioStoreName = "PlayerData_Studio_v1",
	-- Seconds between autosaves of each player (also refreshes the session lock).
	AutosaveSeconds = 120,
	-- A lock not refreshed for this long belongs to a server that crashed, so it can be taken.
	-- Must be well over AutosaveSeconds.
	LockStaleSeconds = 600,
	-- When another server still holds a player's lock (they just hopped servers), how many times
	-- to wait and ask again before giving up and asking them to rejoin.
	LockRetries = 6,
	LockRetrySeconds = 5,
	-- Tries per DataStore call before it counts as failed, and the wait between them (doubles).
	CallTries = 4,
	CallRetrySeconds = 1,
	-- Most critters one player can own. This keeps a save from growing forever; at the cap, catching is
	-- refused with a message until the player sells or combines some.
	MaxCritters = 200,
}

-- Sky and lighting themes per floor (src/client/Visuals/SkyThemes). Each player's own device blends
-- the Lighting between floors by their height, so climbing (or a Sky Spring launch) fades one
-- floor's sky into the next. Colors are placeholders to tune: in a Studio playtest the Sky preview
-- panel (Config.Dev.SkyPreview) scrubs the height and prints the live values as a theme.
Config.SkyThemes = {
	-- A floor's theme holds fully from HoldBelow studs under its base to HoldAbove over it, so its
	-- course and its return cloud (50 under a sky layer) stay on-theme. Between floors it blends.
	HoldBelow = 100,
	HoldAbove = 200,
	-- Extra Atmosphere haze at the middle of a blend (0 at both ends), so the sky goes soft in
	-- between floors and a skybox swap there can't be seen.
	MidHaze = 2.5,
	-- A floor's skybox (if it gives one) takes over at this point of the blend from the floor below.
	SkyboxSwapAt = 0.5,
	-- One theme per floor, in Config.World.Layers order. Missing fields keep the place's value.
	--   atmosphere: Atmosphere Color, Decay, Density, Offset, Glare, Haze
	--   lighting: Lighting Ambient, OutdoorAmbient, Brightness, ClockTime
	--   tint: a ColorCorrection TintColor, Saturation, Contrast, Brightness
	--   skybox: optional Sky textures { Bk, Dn, Ft, Lf, Rt, Up } (rbxassetid strings)
	Floors = {
		-- Meadow Hills: a clear, fresh morning, soft green-gold horizon.
		{
			atmosphere = {
				Color = Color3.fromRGB(205, 225, 240),
				Decay = Color3.fromRGB(125, 150, 115),
				Density = 0.3,
				Offset = 0.25,
				Glare = 0,
				Haze = 0,
			},
			lighting = {
				Ambient = Color3.fromRGB(75, 75, 75),
				OutdoorAmbient = Color3.fromRGB(110, 110, 105),
				Brightness = 3,
				ClockTime = 14.5,
			},
			tint = { TintColor = Color3.fromRGB(255, 255, 250), Saturation = 0.05, Contrast = 0, Brightness = 0 },
		},
		-- Kite Cliffs: high and breezy at golden hour, peach sky and coral horizon.
		{
			atmosphere = {
				Color = Color3.fromRGB(255, 215, 190),
				Decay = Color3.fromRGB(230, 135, 120),
				Density = 0.28,
				Offset = 0.3,
				Glare = 0.4,
				Haze = 0.5,
			},
			lighting = {
				Ambient = Color3.fromRGB(95, 80, 80),
				OutdoorAmbient = Color3.fromRGB(135, 115, 110),
				Brightness = 2.6,
				ClockTime = 16.8,
			},
			tint = { TintColor = Color3.fromRGB(255, 240, 228), Saturation = 0.12, Contrast = 0.03, Brightness = 0 },
		},
		-- Rainbow Rafters: just after the rain. A washed lavender sky, soft light, colours fresh.
		{
			atmosphere = {
				Color = Color3.fromRGB(214, 210, 246),
				Decay = Color3.fromRGB(150, 150, 214),
				Density = 0.32,
				Offset = 0.25,
				Glare = 0.2,
				Haze = 1.3,
			},
			lighting = {
				Ambient = Color3.fromRGB(92, 88, 108),
				OutdoorAmbient = Color3.fromRGB(128, 122, 146),
				Brightness = 2.7,
				ClockTime = 10.2,
			},
			tint = { TintColor = Color3.fromRGB(250, 246, 255), Saturation = 0.1, Contrast = 0.02, Brightness = 0.01 },
		},
		-- Thunder Shelf: the hour before a storm. Plum dusk overhead, a pink glow along the horizon. (The
		-- sun is high enough to light the moss, and the haze thick enough to hide the horizon's edge.)
		{
			atmosphere = {
				Color = Color3.fromRGB(196, 170, 214),
				Decay = Color3.fromRGB(250, 214, 190),
				Density = 0.3,
				Offset = 0.2,
				Glare = 0.35,
				Haze = 2.2,
			},
			lighting = {
				Ambient = Color3.fromRGB(104, 94, 126),
				OutdoorAmbient = Color3.fromRGB(150, 144, 160),
				Brightness = 2.8,
				ClockTime = 16.4,
			},
			tint = { TintColor = Color3.fromRGB(250, 240, 255), Saturation = 0.12, Contrast = 0.03, Brightness = 0.01 },
		},
	},
}

-- Player settings applied by the server.
Config.Players = {
	-- Seconds before a character respawns after dying (Roblox default is 5).
	RespawnTime = 0.5,
}

-- Wind lanes (layer 4, src/client/Movement/WindLanes): each blows for `Blow` seconds out of every
-- `Period`, on the server's clock, with streaks in the air for `Warn` seconds before. A lane's push is
-- in Layouts (studs/s). Something solid within `Shelter` studs upwind of you stops it.
Config.Gusts = {
	Period = 4.5,
	Warn = 0.9,
	Blow = 1.6,
	Ease = 0.25, -- how long a gust takes to build up and die down, seconds
	Shelter = 7,
	Sound = { Id = "rbxassetid://9114057104", Volume = 0.7, Range = 90 },
}

-- The storm clouds round layer 4 glow from inside now and then (src/client/Visuals/StormGlow). Slow and
-- faint on purpose: never a flash. Seconds between glows of one cloud, seconds each takes, and how far
-- its colour goes toward `Color` (0 to 1). Off for players who asked their device for less motion.
Config.StormGlow = {
	Every = NumberRange.new(7, 18),
	Takes = 1.6,
	Strength = 0.45,
	Color = Color3.fromRGB(190, 236, 232),
}

-- Developer tools. All off by default; they only ever run inside Studio.
Config.Dev = {
	-- Build the jump-measurement course (src/server/Dev/JumpLab) when a Studio playtest starts.
	JumpLab = false,
	-- Rebuild the graybox (src/server/Dev/GrayboxBuilder) when a Studio playtest starts. The graybox
	-- normally lives in the place (built once in Edit mode); this is only for quick layout iteration.
	Graybox = false,
	-- Studio only: every player can sprint before reaching layer 2. Nothing is saved, so turning this
	-- off brings back each player's real (saved) unlock. Never applies in a live server.
	UnlockSprint = true,
	-- The same for the double jump (layer 3).
	UnlockDoubleJump = true,
	-- Studio only: the Sky preview panel (src/client/Dev/SkyPreview) on the right of the screen in
	-- playtests. Drag to preview the sky at any height, freeze the blend to tweak Lighting by hand,
	-- and print the live values as a Config.SkyThemes floor.
	SkyPreview = true,
}

return Config
