--[[
	Islands: the big sky islands as data (docs/sky-islands-layer1.md). One main island per zone; the
	obby stages in Layouts join them. IslandBuilder (server, Studio-only) builds the terrain and props
	from this table, and GrayboxBuilder reads the hiding spots and the island outlines for the
	gameplay pieces (spawn markers, hiding spots, route zones, checkpoint volumes).

	All coordinates are absolute studs. `top` is the island's meadow height (y); everything else on
	the island sits on it unless it has its own y.

	Per island:
	  lobes       { x, z, r }: circles that together make the island's outline at `top`. A lobe's
	              underside tapers into rock spires `depth` below.
	  hills       { x, z, r, h }: grassy rises on top (stepped cylinders, so they stay inside the
	              island and never poke out of its sides).
	  ponds       { x, z, r }: water set into the meadow. `fall` sends a stream to the rim at
	              { x, z } and a waterfall from there down into the cloud sea.
	  paths       polylines of { x, z } (stone pavers 5 wide), joining the island's gates.
	  trees       { x, z, size, kind } kind = "round" (default) | "hero" | "pine"; `y` for a tree
	              on a hill.
	  buildings   { kind, x, z, rot (degrees), y? }: "cottage", "barn", "windmill", "gazebo", "well".
	  shrubs      { x, z, size? }: cloud shrubs, white puff clusters the disguised critters blend
	              into. Most sit beside a hiding spot.
	  flowers     { x, z, r, n }: a patch of n daisies within r.
	  hideSpots   { x, z, note }: where this island's critters can hide. Each spawn marker hops to a
	              random free spot whenever it rolls a new critter. Each is on flat meadow with ~7
	              studs of open floor around it for the decoy clouds.
	  spawns      how many critters hide on the island at once (the zone's spawn count).
	  featureSlots { name, x, z, y?, note }: empty anchors where later features go (mini-obbies,
	              secrets, an NPC). IslandBuilder puts an invisible part there; nothing uses it yet.
]]

local Islands = {}

Islands.Layer1 = {
	-- Daisy Loop island: a meadow village. You land on its west terrace off the Loop's stones.
	-- The Spur leaves its north gate, the fast drop its east gate, the safe path its south-east rim.
	Daisy = {
		zone = "Loop",
		title = "Daisy Loop",
		top = 20,
		depth = 15, -- keeps the spires above the hub ground (the island floats over the catch cloud)
		lobes = {
			{ 0, -88, 34 },
			{ -24, -72, 16 },
			{ 22, -110, 14 },
			{ 30, -82, 14 },
			{ 16, -62, 14 },
			{ -20, -108, 16 },
		},
		hills = {
			{ 4, -96, 15, 6 }, -- the big tree's hill
			{ -16, -80, 9, 3 },
		},
		ponds = {
			{ -14, -112, 6, fall = { -26, -120 } },
		},
		paths = {
			{ { -38, -69.5 }, { -22, -72 }, { -6, -78 }, { 12, -80 }, { 30, -82 }, { 43, -82 } },
			{ { -6, -78 }, { 0, -68 }, { 14, -56 } },
			{ { 12, -80 }, { 18, -98 }, { 22, -112 }, { 24, -121 } },
		},
		trees = {
			{ 4, -96, 1.6, kind = "hero", y = 26 },
			{ -30, -86, 0.8 },
			{ -8, -118, 0.9 },
			{ 8, -116, 0.7 },
			{ 30, -96, 0.8 },
			{ 22, -66, 0.7 },
			{ -28, -60, 0.6 },
			{ 36, -72, 0.6 },
		},
		buildings = {
			{ kind = "cottage", x = -6, z = -62, rot = 180 },
			{ kind = "cottage", x = 26, z = -94, rot = 90, scale = 0.85 },
			{ kind = "well", x = 6, z = -74, rot = 0 },
		},
		shrubs = {
			{ -31, -77 },
			{ -24, -82, 1.2 },
			{ -2, -107 },
			{ 15, -108, 0.9 },
			{ 35, -100 },
			{ 36, -76, 1.1 },
			{ 13, -70 },
			{ -21, -58 },
			{ -12, -96, 0.8 },
			{ -34, -96, 1.3 },
			{ 0, -50, 0.9 },
		},
		flowers = {
			{ -26, -68, 6, 14 },
			{ 18, -88, 5, 10 },
			{ -4, -104, 4, 8 },
			{ 28, -110, 4, 8 },
			{ 4, -58, 4, 8 },
		},
		hideSpots = {
			{ -28, -80, note = "west meadow, cloud shrubs" },
			{ -4, -114, note = "past the pond, by the north trees" },
			{ 12, -112, note = "north trees" },
			{ 30, -110, note = "north-east corner, under the way-down bridge" },
			{ 26, -74, note = "east meadow" },
			{ 12, -66, note = "by the well" },
			{ -18, -62, note = "behind the south cottage" },
			{ -18, -94, note = "under the little hill" },
		},
		spawns = 2,
		featureSlots = {
			{
				name = "HeroTreeClimb",
				x = 4,
				z = -96,
				y = 26,
				note = "climb the big tree's branches: a short mini-obby to a lookout",
			},
			{
				name = "UndersideLedges",
				x = -30,
				z = -100,
				y = 12,
				note = "ledges round the island's underside: a secret nook",
			},
			{ name = "VillageNPC", x = 0, z = -74, note = "a villager who explains the hunt" },
		},
	},

	-- Windmill Spur island: farmland with a windmill on its hill. You land on its south terrace off
	-- the Spur's stones; the Summit leaves its west gate; its way down starts on its south rim.
	Windmill = {
		zone = "Spur",
		title = "Windmill Spur",
		top = 36,
		depth = 26,
		lobes = {
			{ 50, -246, 40 },
			{ 28, -212, 12 },
			{ 84, -226, 18 },
			{ 74, -274, 18 },
			{ 20, -262, 14 },
		},
		hills = {
			{ 68, -250, 17, 8 }, -- windmill hill
			{ 38, -238, 8, 3 },
		},
		ponds = {
			{ 90, -228, 6, fall = { 101, -226 } },
		},
		paths = {
			{ { 24, -205 }, { 30, -220 }, { 40, -228 }, { 52, -236 }, { 60, -246 } },
			{ { 30, -220 }, { 22, -236 }, { 12, -246 } },
			{ { 40, -228 }, { 40, -214 } },
		},
		trees = {
			{ 16, -226, 0.8 },
			{ 88, -212, 0.8 },
			{ 30, -276, 0.9 },
			{ 84, -282, 0.7 },
			{ 100, -240, 0.6 },
			{ 52, -280, 0.7 },
		},
		buildings = {
			{ kind = "windmill", x = 68, z = -250, rot = 200, y = 44 },
			{ kind = "barn", x = 34, z = -258, rot = 90 },
			{ kind = "cottage", x = 62, z = -218, rot = 180, scale = 0.8 },
		},
		crops = {
			{ x = 80, z = -268, w = 18, d = 14, rows = 5, rot = 0 },
			{ x = 50, z = -268, w = 12, d = 12, rows = 4, rot = 90 },
		},
		haystacks = {
			{ 46, -254 },
			{ 26, -244 },
			{ 76, -232 },
		},
		shrubs = {
			{ 40, -219 },
			{ 33, -224, 0.9 },
			{ 12, -258 },
			{ 46, -276, 1.1 },
			{ 86, -214, 0.9 },
			{ 92, -264 },
			{ 50, -248, 0.8 },
			{ 60, -228 },
			{ 18, -270, 1.2 },
		},
		flowers = {
			{ 20, -236, 5, 10 },
			{ 56, -224, 4, 8 },
			{ 94, -248, 4, 8 },
		},
		hideSpots = {
			{ 36, -222, note = "by the landing path" },
			{ 14, -262, note = "south-west meadow" },
			{ 38, -272, note = "beside the small field" },
			{ 80, -218, note = "north-east corner, by the tree" },
			{ 60, -277, note = "between the two fields" },
			{ 46, -250, note = "haystack corner by the barn" },
			{ 50, -216, note = "between the cottage and the path" },
		},
		spawns = 2,
		featureSlots = {
			{
				name = "WindmillBladesRide",
				x = 68,
				z = -250,
				y = 60,
				note = "ride or hop the windmill's turning blades",
			},
			{ name = "BarnLoft", x = 34, z = -258, y = 46, note = "a loft parkour inside the barn" },
			{ name = "WaterfallCave", x = 99, z = -226, y = 28, note = "a nook behind the waterfall" },
		},
	},

	-- Hilltop Summit island: the top of the layer. A tall hill with a pavilion on it, a lake, and
	-- twin waterfalls. You land on its east terrace off the Summit's stones; its way down starts on
	-- its south-east rim.
	Hilltop = {
		zone = "Summit",
		title = "Hilltop Summit",
		top = 52,
		depth = 34,
		lobes = {
			{ -118, -250, 42 },
			{ -88, -248, 12 },
			{ -146, -222, 18 },
			{ -140, -284, 18 },
			{ -100, -276, 14 },
		},
		hills = {
			{ -128, -250, 22, 12 }, -- the summit hill, pavilion on top
			{ -152, -282, 9, 4 },
		},
		ponds = {
			{ -100, -228, 7, fall = { -92, -217 } },
			{ -148, -212, 5, fall = { -150, -205 } },
		},
		paths = {
			{ { -79, -244 }, { -96, -246 }, { -104, -250 }, { -110, -258 } },
			{ { -104, -250 }, { -100, -262 }, { -100, -270 } },
			{ { -104, -250 }, { -108, -238 }, { -114, -228 } },
		},
		steps = {
			-- stone steps up the summit hill from the east path to the pavilion
			{ from = { -110, -250 }, to = { -124, -250 }, bottom = 52, top = 64 },
		},
		trees = {
			{ -88, -262, 0.8, kind = "pine" },
			{ -150, -240, 1.0, kind = "pine" },
			{ -158, -260, 0.9, kind = "pine" },
			{ -132, -226, 0.8 },
			{ -112, -290, 0.9 },
			{ -142, -300, 0.7, kind = "pine" },
			{ -94, -234, 0.6 },
			{ -160, -228, 0.7 },
		},
		buildings = {
			{ kind = "gazebo", x = -128, z = -250, rot = 0, y = 64 },
			{ kind = "cottage", x = -138, z = -280, rot = 45, scale = 0.75 },
		},
		shrubs = {
			{ -92, -256 },
			{ -107, -265, 0.9 },
			{ -110, -220 },
			{ -152, -230, 1.2 },
			{ -127, -292 },
			{ -150, -262, 0.9 },
			{ -98, -284 },
		},
		flowers = {
			{ -96, -240, 4, 8 },
			{ -120, -280, 5, 10 },
			{ -140, -214, 4, 8 },
		},
		hideSpots = {
			{ -96, -258, note = "by the landing, cloud shrubs" },
			{ -116, -222, note = "near the lake" },
			{ -150, -232, note = "north-west pines" },
			{ -124, -284, note = "south meadow" },
			{ -152, -258, note = "west meadow behind the hill" },
			{ -100, -282, note = "south-east rim" },
		},
		spawns = 2,
		featureSlots = {
			{
				name = "PavilionRoof",
				x = -128,
				z = -250,
				y = 76,
				note = "a jump to the pavilion roof for a rare-spawn perch",
			},
			{ name = "CliffSteps", x = -160, z = -250, y = 44, note = "hidden stepping stones down the west cliff" },
			{ name = "LakeIsland", x = -100, z = -228, note = "stepping stones across the lake" },
		},
	},
}

-- The islands of a layer in zone order (Loop, Spur, Summit).
Islands.Order = { Layer1 = { "Daisy", "Windmill", "Hilltop" } }

return Islands
