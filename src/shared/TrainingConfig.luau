--[[
	TrainingConfig: every number for Springboard training (design-plan.md §4 "Springboard training").

	Read by the server (src/server/Services/TrainingService) and the client mini game
	(src/client/Ui/TrainingGame), so both sides judge a press the same way. All numbers are first
	guesses, to tune in playtests.

	The mini game: a ring with a highlighted zone and a smaller Perfect zone in its middle. A hand
	spins round the ring, clockwise to start. Tap (Space on PC, tap anywhere on a phone) while the
	hand is in the zone:
	  - Good (in the zone) or Perfect (in the inner zone): +Bounce, the streak goes up, the hand
	    speeds up and turns round, and the zone jumps to a new place ahead of it.
	  - Miss (tapped outside the zone, or the hand swept right past it): the streak, the speed and
	    the training multiplier all go back to the start, and taps are ignored for a moment.

	Bounce per hit = BaseGain x board multiplier x streak multiplier x (Perfect ? PerfectMultiplier : 1)
	The streak multiplier is 1 + StreakStep x streak, capped at MaxStreakMultiplier.
]]

local TrainingConfig = {}

TrainingConfig.Game = {
	-- Bounce a Good hit gives on the Wooden Board with no streak.
	BaseGain = 1,
	-- A Perfect hit multiplies the gain by this (design-plan.md: "a Perfect tap counts double").
	PerfectMultiplier = 2,
	-- Each hit in a row adds this to the streak multiplier...
	StreakStep = 0.1,
	-- ...up to this cap (reached on the 20th hit in a row).
	MaxStreakMultiplier = 3,

	-- Hand speed, degrees per second. It starts at StartSpeed (a lap in ~2.6 s), multiplies by
	-- SpeedUp on every hit, and never goes past MaxSpeed (a lap in ~1 s).
	StartSpeed = 140,
	SpeedUp = 1.07,
	MaxSpeed = 360,
	-- Turn round after every hit (true), or keep going clockwise.
	ReverseOnHit = true,

	-- Half-widths in degrees, so the zone is 2 x ZoneHalf wide. The zone narrows by ZoneShrink per
	-- hit in a row, down to MinZoneHalf; it's back to full width after a miss.
	ZoneHalf = 26,
	ZoneShrink = 0.5,
	MinZoneHalf = 16,
	-- The Perfect zone in the middle of the zone.
	PerfectHalf = 6,
	-- After a hit the zone moves to a random spot this many degrees ahead of the hand (in the
	-- direction it now turns), measured to the zone's centre.
	ZoneJumpMin = 100,
	ZoneJumpMax = 230,
	-- But never closer than this many seconds of travel to the zone's near edge, so there's always
	-- time to react. Without it, near full speed the zone could land 0.22 s away: too quick for
	-- anyone, so streaks kept ending around hit 12-15. The jump range is pushed out to keep it.
	MinReactTime = 0.4,
	-- Where the first zone sits, measured clockwise from the hand (180 = straight opposite, so
	-- there's half a lap to react).
	StartZoneOffset = 180,
	-- The zone also creeps round the ring this many degrees per second while you hold a streak of
	-- DriftFromStreak or more (0 turns the creep off). It creeps against the hand, so it comes to you.
	DriftSpeed = 25,
	DriftFromStreak = 5,

	-- Taps are judged this many seconds back along the hand's path. A real tap lands a little after
	-- the moment the player saw (input and screen delay): Connor's playtest taps were a median
	-- 34 ms late, which near full speed pushed on-time taps past the zone's far edge. The
	-- sweep-past miss waits this long past the far edge too, so a slightly late tap still counts.
	InputLag = 0.035,

	-- Auto bounce (the Auto button): bounces by itself every AutoInterval seconds, each worth
	-- AutoGainScale of a plain hit (no streak, no Perfect). Playing by hand always pays more.
	AutoInterval = 1,
	AutoGainScale = 0.5,

	-- Miss penalty: the streak, speed and zone width reset, and taps are ignored for this long.
	MissLockout = 0.5,
	-- Sweeping past the whole zone without tapping counts as a miss.
	PassCountsAsMiss = true,

	-- Server checks (anti-cheat). A hit is only believed if the hand could really be where the
	-- client says: within Tolerance seconds of travel of where the server's own copy of the hand is
	-- (covers ping jitter). And never faster than MinHitInterval apart.
	Tolerance = 0.3,
	MinHitInterval = 0.12,
	-- Training stops if you end up farther than this from your board (studs).
	MaxDistance = 12,
}

--[[
	Board tiers, cheapest first. Tier 1 is free and every player starts with it. Buying the next
	tier costs Coins (EconomyService) and swaps your board's look. Add a tier by adding a row.

	Model names the board's mesh model in ServerStorage.Springboards (made in Blender: see
	docs/springboard-models.md), and DeckHeight is the height of its deck top in studs. If that model
	is missing, Look.Kind picks a stand-in built from parts: "Plank" (a deck on four posts), "Coil"
	(a deck on springs) or "Trampoline" (a mat in a ring frame); stand-ins use Placement.DeckHeight.
	Sign paints the board's sign in the model's own colours (plate, its trim and the text
	outline, post). Multipliers are the design plan's; costs are re-scaled to the x50-a-floor economy
	(Config.Economy.FloorBase) so each tier takes a few minutes of the income of the floor you buy
	it on. First guesses: tune in playtests.
]]
TrainingConfig.Boards = {
	{
		Name = "Wooden Board",
		Model = "WoodenBoard",
		Sign = { Plate = Color3.fromHex("E8B98A"), Trim = Color3.fromHex("A8774C"), Post = Color3.fromHex("D49A66") },
		DeckHeight = 1.6,
		Cost = 0,
		Multiplier = 1,
		Look = {
			Kind = "Plank",
			Deck = Color3.fromRGB(176, 124, 74),
			DeckMaterial = Enum.Material.WoodPlanks,
			Frame = Color3.fromRGB(112, 76, 44),
			FrameMaterial = Enum.Material.Wood,
			Accent = Color3.fromRGB(232, 196, 120),
		},
	},
	{
		Name = "Coil Spring",
		Model = "CoilSpring",
		Sign = { Plate = Color3.fromHex("9FE3C9"), Trim = Color3.fromHex("4F8F80"), Post = Color3.fromHex("C9D1DC") },
		DeckHeight = 2.8,
		Cost = 250,
		Multiplier = 3,
		Look = {
			Kind = "Coil",
			Deck = Color3.fromRGB(196, 140, 84),
			DeckMaterial = Enum.Material.WoodPlanks,
			Frame = Color3.fromRGB(170, 176, 186),
			FrameMaterial = Enum.Material.Metal,
			Accent = Color3.fromRGB(240, 90, 80),
		},
	},
	{
		Name = "Trampoline",
		Model = "Trampoline",
		Sign = { Plate = Color3.fromHex("7EC8F0"), Trim = Color3.fromHex("B5544A"), Post = Color3.fromHex("F27B6B") },
		DeckHeight = 2.3,
		Cost = 50_000,
		Multiplier = 10,
		Look = {
			Kind = "Trampoline",
			Deck = Color3.fromRGB(60, 80, 140),
			DeckMaterial = Enum.Material.Fabric,
			Frame = Color3.fromRGB(80, 170, 240),
			FrameMaterial = Enum.Material.SmoothPlastic,
			Accent = Color3.fromRGB(255, 220, 90),
		},
	},
	{
		Name = "Spring Stack",
		Model = "SpringStack",
		Sign = { Plate = Color3.fromHex("F27B6B"), Trim = Color3.fromHex("A9524A"), Post = Color3.fromHex("FFF7EA") },
		DeckHeight = 3.3,
		Cost = 3e6,
		Multiplier = 35,
		Look = {
			Kind = "Coil",
			Deck = Color3.fromRGB(120, 200, 140),
			DeckMaterial = Enum.Material.SmoothPlastic,
			Frame = Color3.fromRGB(250, 250, 250),
			FrameMaterial = Enum.Material.Metal,
			Accent = Color3.fromRGB(80, 160, 110),
		},
	},
	{
		Name = "Jet Spring",
		Model = "JetSpring",
		Sign = { Plate = Color3.fromHex("5F7390"), Trim = Color3.fromHex("3F4F6B"), Post = Color3.fromHex("F27B6B") },
		DeckHeight = 3.4,
		Cost = 150e6,
		Multiplier = 120,
		Look = {
			Kind = "Coil",
			Deck = Color3.fromRGB(70, 74, 84),
			DeckMaterial = Enum.Material.DiamondPlate,
			Frame = Color3.fromRGB(255, 140, 40),
			FrameMaterial = Enum.Material.Neon,
			Accent = Color3.fromRGB(255, 200, 80),
		},
	},
	{
		Name = "Comet Coil",
		Model = "CometCoil",
		Sign = { Plate = Color3.fromHex("F8B58F"), Trim = Color3.fromHex("4C93B3"), Post = Color3.fromHex("BFE6F5") },
		DeckHeight = 3.62,
		Cost = 7.5e9,
		Multiplier = 400,
		Look = {
			Kind = "Trampoline",
			Deck = Color3.fromRGB(40, 30, 80),
			DeckMaterial = Enum.Material.Glass,
			Frame = Color3.fromRGB(140, 220, 255),
			FrameMaterial = Enum.Material.Neon,
			Accent = Color3.fromRGB(200, 120, 255),
		},
	},
	{
		Name = "Star Spring",
		Model = "StarSpring",
		Sign = { Plate = Color3.fromHex("C9B8EC"), Trim = Color3.fromHex("8E7BBF"), Post = Color3.fromHex("F4F1EA") },
		DeckHeight = 4.0,
		Cost = 400e9,
		Multiplier = 1500,
		Look = {
			Kind = "Trampoline",
			Deck = Color3.fromRGB(255, 236, 160),
			DeckMaterial = Enum.Material.Foil,
			Frame = Color3.fromRGB(255, 200, 60),
			FrameMaterial = Enum.Material.Neon,
			Accent = Color3.fromRGB(255, 255, 255),
		},
	},
}

-- Feedback sounds (made for this game: roblox-research/ideas/bounce-to-the-clouds/art/audio/
-- training/make_sounds.py). Players can mute them in Settings ("Training sounds").
TrainingConfig.Sounds = {
	Good = { Id = "rbxassetid://79021510145658", Volume = 0.5 },
	Perfect = { Id = "rbxassetid://80830379532090", Volume = 0.6 },
	Miss = { Id = "rbxassetid://126322312420959", Volume = 0.45 },
}

-- Where each player's board sits on their nest plot, in the plot's own space (the plot's -Z faces
-- the plaza; the pen is off its +X side; you spawn at (0, 4, 4)). The board's footprint is
-- Size.X by Size.Y studs, and its deck top is DeckHeight above the plot.
TrainingConfig.Placement = {
	Offset = Vector3.new(-5.5, 0, 4.5),
	Size = Vector2.new(7, 7),
	-- Deck top of the stand-in boards (a mesh board has its own DeckHeight, above).
	DeckHeight = 1.6,
	-- How high your character bobs above the deck while training, and the extra hop on a hit (studs).
	Bob = 1.2,
	HitHop = 3.5,
	-- Seconds per idle bob.
	BobSeconds = 0.6,
}

-- Deck height of a tier's board: its model's DeckHeight, or the stand-in's when the model isn't
-- in ServerStorage.Springboards (`hasModel` false).
function TrainingConfig.deckHeight(tier: number?, hasModel: boolean?): number
	local board = TrainingConfig.board(tier)
	if hasModel ~= false and board.DeckHeight then
		return board.DeckHeight
	end
	return TrainingConfig.Placement.DeckHeight
end

-- The board tier for a tier number that may be out of range (clamped to the table).
function TrainingConfig.board(tier: number?)
	local n = math.clamp(math.floor(tonumber(tier) or 1), 1, #TrainingConfig.Boards)
	return TrainingConfig.Boards[n], n
end

-- The streak multiplier after `streak` hits in a row.
function TrainingConfig.streakMultiplier(streak: number): number
	local g = TrainingConfig.Game
	return math.min(1 + g.StreakStep * streak, g.MaxStreakMultiplier)
end

-- The zone's half-width with `streak` hits in a row.
function TrainingConfig.zoneHalf(streak: number): number
	local g = TrainingConfig.Game
	return math.max(g.ZoneHalf - g.ZoneShrink * streak, g.MinZoneHalf)
end

-- Bounce for one hit.
function TrainingConfig.gain(tier: number, streak: number, perfect: boolean): number
	local g = TrainingConfig.Game
	local board = TrainingConfig.board(tier)
	local value = g.BaseGain * board.Multiplier * TrainingConfig.streakMultiplier(streak)
	if perfect then
		value *= g.PerfectMultiplier
	end
	return math.max(1, math.floor(value + 0.5))
end

-- Smallest signed difference a - b in degrees, in (-180, 180].
function TrainingConfig.angleDiff(a: number, b: number): number
	local d = (a - b) % 360
	if d > 180 then
		d -= 360
	end
	return d
end

--[[
	The shared game state, stepped identically on client and server. Both sides make it from the
	same seed, so the zone jumps to the same place after every hit without a round trip.
]]
export type State = {
	seed: number,
	rng: Random,
	draws: number, -- how many zone jumps the rng has made (to rebuild it after a resync)
	angle: number, -- the hand, degrees clockwise from 12 o'clock
	dir: number, -- 1 clockwise, -1 anticlockwise
	speed: number,
	streak: number,
	zone: number, -- the zone's centre, degrees
	-- How far the hand has travelled since it last left a hit or a miss, and how far that was from
	-- the far edge of the zone (for "swept past it").
	travel: number,
	passAt: number,
}

local function placeZone(state: State)
	local g = TrainingConfig.Game
	-- After apply() has bumped streak and speed, so this is the speed the hand will travel at.
	-- From DriftFromStreak on the zone also creeps towards the hand, so count that speed too.
	local closing = state.speed + (if g.DriftSpeed > 0 and state.streak >= g.DriftFromStreak then g.DriftSpeed else 0)
	local lo = math.max(g.ZoneJumpMin, closing * g.MinReactTime + TrainingConfig.zoneHalf(state.streak))
	local hi = math.max(g.ZoneJumpMax, lo + 40)
	state.zone = (state.angle + state.dir * state.rng:NextNumber(lo, hi)) % 360
	state.draws += 1
end

-- Distance the hand travels from where it is to the far edge of the zone.
local function farEdge(state: State): number
	local ahead = (TrainingConfig.angleDiff(state.zone, state.angle) * state.dir) % 360
	return ahead + TrainingConfig.zoneHalf(state.streak)
end

function TrainingConfig.newState(seed: number): State
	local state: State = {
		seed = seed,
		rng = Random.new(seed),
		draws = 0,
		angle = 0,
		dir = 1,
		speed = TrainingConfig.Game.StartSpeed,
		streak = 0,
		zone = 0,
		travel = 0,
		passAt = 0,
	}
	state.zone = TrainingConfig.Game.StartZoneOffset % 360
	state.passAt = farEdge(state)
	return state
end

-- Moves the hand (and a drifting zone) on by dt seconds. Returns true if the hand just swept
-- past the whole zone (a miss when PassCountsAsMiss).
function TrainingConfig.advance(state: State, dt: number): boolean
	local g = TrainingConfig.Game
	local step = state.speed * dt
	state.angle = (state.angle + state.dir * step) % 360
	state.travel += step
	if g.DriftSpeed > 0 and state.streak >= g.DriftFromStreak then
		local drift = g.DriftSpeed * dt
		state.zone = (state.zone - state.dir * drift) % 360
		-- The zone comes towards the hand, so the far edge comes closer too.
		state.passAt -= drift
	end
	return g.PassCountsAsMiss and state.travel > state.passAt + state.speed * g.InputLag
end

-- Where a tap with the hand at `angle` is judged: InputLag seconds back along its path.
function TrainingConfig.judgedAngle(state: State, angle: number): number
	return (angle - state.dir * state.speed * TrainingConfig.Game.InputLag) % 360
end

-- How a tap with the hand at `angle` scores: "perfect", "good" or "miss".
-- Perfect uses the lag-corrected angle; a hit counts if either that or the hand as drawn is in the
-- zone, so the correction only ever adds room (a hand visibly in the green never says miss).
function TrainingConfig.judge(state: State, angle: number): string
	local off = math.abs(TrainingConfig.angleDiff(TrainingConfig.judgedAngle(state, angle), state.zone))
	local raw = math.abs(TrainingConfig.angleDiff(angle, state.zone))
	local half = TrainingConfig.zoneHalf(state.streak)
	if off <= TrainingConfig.Game.PerfectHalf then
		return "perfect"
	elseif off <= half or raw <= half then
		return "good"
	end
	return "miss"
end

-- Applies a scored tap (or a sweep-past miss) to the state.
function TrainingConfig.apply(state: State, result: string)
	local g = TrainingConfig.Game
	if result == "miss" then
		state.streak = 0
		state.speed = g.StartSpeed
		-- Start again as at the beginning: the zone straight across from the hand, so the hand
		-- can't sweep through it during the miss lockout and count a second miss.
		state.zone = (state.angle + state.dir * g.StartZoneOffset) % 360
	else
		state.streak += 1
		state.speed = math.min(state.speed * g.SpeedUp, g.MaxSpeed)
		if g.ReverseOnHit then
			state.dir = -state.dir
		end
		placeZone(state)
	end
	state.travel = 0
	state.passAt = farEdge(state)
end

-- Rebuilds the rng after a resync, so both sides draw the same next zone.
function TrainingConfig.reseed(state: State, seed: number, draws: number)
	state.seed = seed
	state.rng = Random.new(seed)
	for _ = 1, draws do
		state.rng:NextNumber()
	end
	state.draws = draws
end

return TrainingConfig
