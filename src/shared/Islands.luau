--[[
	Islands: the big sky islands as data (docs/sky-islands-layer1.md). One plateau per zone, each
	at least 500 studs across; Layouts places them in a crescent round the cloud lake and joins them
	with cliffs (layout B). IslandBuilder (server,
	Studio-only) builds the terrain and props from this table, and GrayboxBuilder reads the hiding
	spots and the island outlines for the gameplay pieces (spawn markers, hiding spots, route zones,
	checkpoint volumes).

	Coordinates here are LOCAL to the island: studs from its center, x east, z south (north is -z).
	Where each island sits is the course's business: Layouts.Layer<n>.islandCenters gives each
	island's center, with y = its meadow height (`top`). Islands.placed() turns an island into world
	coordinates; the builders only ever use that.

	Per island:
	  lobes       { x, z, r }: circles that together make the island's outline. The first is the
	              main body (radius 250); the rest are bumps that break up its rim. A lobe's
	              underside tapers into rock spires `depth` below the top.
	  hills       { x, z, r, h }: grassy rises on top (stepped cylinders, so they stay inside the
	              island and never poke out of its sides).
	  ponds       { x, z, r }: water set into the meadow. `fall` sends a stream toward { x, z } out
	              to the rim and a waterfall from there down into the cloud sea.
	  paths       polylines of { x, z } (stone pavers), joining the landing, gates and landmarks.
	  steps       { from, to }: stone steps up a hill, from its foot to near its top.
	  trees       hand-placed trees { x, z, size, kind, y? } kind = "round" | "hero" | "pine"; y is
	              studs over the meadow (for a tree on a hill top).
	  groves      { x, z, r, n, kind? }: n trees scattered within r (kind "pine", "round" or "mixed").
	  orchards    { x, z, rows, cols, spacing }: a grid of round fruit trees.
	  scatterTrees  how many lone trees to scatter over the open meadow.
	  buildings   { kind, x, z, rot (degrees: 0 faces north, 90 west, 180 south, 270 east), y?, scale? }:
	              "cottage", "barn", "windmill", "gazebo", "well".
	  village     a canal-house village (docs/canal-village.md): square { x0, z0, x1, z1 } paved;
	              canals { x0, z0, x1, z1 } of water sunk into the meadow with stone quays;
	              rows { x, z, rot, houses } of canal houses (CanalHouses.house's spec) centred on
	              x, z; props { kind, x, z, rot? }: lamp, planter, bike, railing, footbridge.
	  crops       { x, z, w, d, rows }: fields of wheat.
	  haystacks   { x, z }.
	  shrubFields { x, z, r, n }: meadows of cloud shrubs, the white puff clusters the disguised
	              critters blend into. Every hiding spot also gets two or three shrubs of its own.
	  flowers     { x, z, r, n }: a patch of n daisies within r. `scatterFlowers` more random patches.
	  hideSpots   { x, z, note }: where this island's critters can hide. Each spawn marker hops to a
	              random free spot whenever it rolls a new critter. Each is on flat meadow (off every
	              hill) with ~10 studs of open floor around it for the decoy clouds.
	              `kinds` lists what else than a cloud suits the spot (src/shared/HidingSpots).
	  kinds       the same for every spot of the island that doesn't say.
	  spawns      how many critters hide on the island at once (the zone's spawn count).
	  cave        (Daisy) the Waterfall Cave: room, mouth and stairs rectangles, floor depth.
	  subIslands  { x, z, r, dy }: small floating islands round the main one, r studs across the
	              middle and dy studs above (or below, negative) its meadow. Scenery for now: a
	              tree or two and some cloud shrubs; later they can hold secrets or rare spawns.
	  featureSlots { name, x, z, y?, note }: empty anchors where later features go (mini-obbies,
	              secrets, an NPC). IslandBuilder puts an invisible part there; nothing uses it yet.

	Keep the course's spots on the rim clear (the stage terraces, gates and bridge landings that
	Layouts puts there): the notes on each island say where they are.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Layouts = require(ReplicatedStorage.Shared.Layouts)

local Islands = {}

Islands.Layer1 = {
	-- Daisy plateau (Loop): the crescent's south-west leg. A meadow village round a big hill with the
	-- giant tree on top, and an arm running north to the foot of Windmill's cliff (Layouts.cliffs).
	-- The lake is north-east. Course spots: the Loop's terrace (-46, 249) south; the deposit box
	-- (-14, 234); the Lake Leap dock (203, 128) east; the Spur's gate (-24, -450) at the cliff's foot;
	-- the drop from Windmill lands at (-108, -532); the Waterfall Cave in the west cliff (`cave`).
	Daisy = {
		zone = "Loop",
		title = "Daisy Loop",
		depth = 80,
		lobes = {
			{ 0, 0, 250 },
			{ -190, -160, 90 },
			{ 40, -250, 70 },
			{ -260, 40, 70 },
			{ -150, 200, 60 },
			{ -60, -289, 190 }, -- the north arm
			{ -10, -479, 150 }, -- under Windmill's cliff
		},
		hills = {
			{ 0, -20, 110, 40 }, -- the big tree's hill
			{ -150, -80, 60, 18 },
			{ 120, -150, 60, 22 },
			{ -60, -190, 36, 10 },
			{ -40, -330, 55, 14 },
			{ -90, -440, 35, 8 },
		},
		ponds = {
			{ -180, 60, 28, fall = { -330, 60 } },
			{ 160, -40, 18, fall = { 300, -140 } },
		},
		paths = {
			-- the Loop's terrace up to the village green, then on to the big hill
			{ { -46, 240 }, { -30, 212 }, { 10, 208 }, { 40, 192 }, { 40, 160 }, { 20, 90 }, { 0, 92 } },
			-- the east road: green to the Lake Leap dock
			{ { 40, 160 }, { 110, 120 }, { 196, 124 } },
			-- the west road past the pond to the Waterfall Cave's stairs
			{ { 20, 90 }, { -80, 80 }, { -145, 66 }, { -140, 20 }, { -240, 24 }, { -262, 36 } },
			-- the north road up the arm to the Spur's gate
			{ { -110, -140 }, { -70, -250 }, { -40, -380 }, { -26, -440 } },
			-- the ring road round the big hill
			{
				{ -80, 80 },
				{ -140, -40 },
				{ -110, -140 },
				{ -20, -150 },
				{ 60, -200 },
				{ 140, -110 },
				{ 200, -30 },
				{ 180, 60 },
			},
			{ { 180, 60 }, { 196, 124 } },
		},
		steps = {
			{ from = { 0, 92 }, to = { 0, -8 } },
		},
		trees = {
			{ 0, -20, 3, kind = "hero" },
		},
		groves = {
			{ -170, -150, 60, 16, kind = "mixed" },
			{ 40, -235, 40, 8 },
			{ -225, -10, 30, 6 },
			{ 200, -110, 35, 8 },
			{ -130, 190, 35, 7 },
		},
		scatterTrees = 30,
		buildings = {
			{ kind = "well", x = 40, z = 160 },
			{ kind = "gazebo", x = -150, z = -80, scale = 0.8 },
		},
		-- The canal village round the green (canal-house kit, docs/canal-village.md): a paved square
		-- with the well, five rows of houses facing it, and a little canal along its south side that
		-- the Loop's path crosses on a footbridge at (40, 183). The path up the big hill leaves the
		-- square's north side between the two north rows; the east road leaves past the north-east
		-- row's corner. Hiding spots (-40, 200) and (90, 195) are kept 10+ studs clear.
		village = {
			square = { x0 = 12, z0 = 130, x1 = 68, z1 = 177 },
			-- (canal edges sit on the 4-stud terrain grid: world z = local z - 451)
			canals = { { x0 = 4, z0 = 179, x1 = 76, z1 = 187 } },
			rows = {
				{ -- north-west, facing the square
					x = -2,
					z = 118,
					rot = 180,
					houses = {
						{ w = 16, storeys = 3, gable = "Step", color = "Rose", door = "Teal", flowers = true },
						{
							w = 12,
							storeys = 4,
							gable = "Neck",
							color = "Powder",
							door = "Coral",
							shutters = "Coral",
							setback = 0.6,
						},
						{ w = 16, storeys = 2, gable = "Bell", color = "Mint", door = "Leaf", shop = true },
					},
				},
				{ -- north-east
					x = 62,
					z = 118,
					rot = 180,
					houses = {
						{ w = 20, storeys = 3, gable = "Bell", color = "Lavender", door = "Teal", shop = true },
						{
							w = 16,
							storeys = 4,
							gable = "Step",
							color = "Peach",
							door = "Teal",
							flowers = true,
							setback = 0.8,
						},
						{ w = 12, storeys = 3, gable = "Spout", color = "Sage", door = "Coral", shutters = "Leaf" },
					},
				},
				{ -- west, facing east
					x = -6,
					z = 154,
					rot = 270,
					houses = {
						{ w = 16, storeys = 3, gable = "Neck", color = "Cream", door = "Coral", flowers = true },
						{ w = 12, storeys = 2, gable = "Step", color = "Terracotta", door = "Teal", setback = 0.6 },
						{ w = 16, storeys = 4, gable = "Bell", color = "Mint", door = "Coral", shutters = "Teal" },
					},
				},
				{ -- east, facing west
					x = 96,
					z = 158,
					rot = 90,
					houses = {
						{ w = 20, storeys = 4, gable = "Step", color = "Powder", door = "Coral", flowers = true },
						{
							w = 16,
							storeys = 3,
							gable = "Neck",
							color = "Rose",
							door = "Leaf",
							shop = true,
							setback = 0.6,
						},
					},
				},
				{ -- south of the canal, facing it
					x = 62,
					z = 205,
					rot = 0,
					houses = {
						{ w = 16, storeys = 3, gable = "Bell", color = "Sage", door = "Coral", flowers = true },
						{
							w = 16,
							storeys = 2,
							gable = "Spout",
							color = "Lavender",
							door = "Teal",
							shutters = "Teal",
							setback = 0.6,
						},
					},
				},
			},
			props = {
				{ kind = "footbridge", x = 40, z = 183, rot = 90 },
				{ kind = "lamp", x = 14, z = 132 },
				{ kind = "lamp", x = 66, z = 132 },
				{ kind = "lamp", x = 12, z = 177.4 },
				{ kind = "lamp", x = 68, z = 177.4 },
				{ kind = "lamp", x = 20, z = 189.6 },
				{ kind = "lamp", x = 70, z = 189.6 },
				{ kind = "planter", x = 19, z = 135 },
				{ kind = "planter", x = 61, z = 135 },
				{ kind = "planter", x = 19, z = 173 },
				{ kind = "planter", x = 61, z = 173 },
				{ kind = "bike", x = 28, z = 190 },
				{ kind = "bike", x = 56, z = 175 },
				-- canal-side railings, open where the square meets the bridge
				{ kind = "railing", x = 10, z = 178.4 },
				{ kind = "railing", x = 18, z = 178.4 },
				{ kind = "railing", x = 26, z = 178.4 },
				{ kind = "railing", x = 54, z = 178.4 },
				{ kind = "railing", x = 62, z = 178.4 },
				{ kind = "railing", x = 70, z = 178.4 },
				{ kind = "railing", x = 10, z = 187.6, rot = 180 },
				{ kind = "railing", x = 18, z = 187.6, rot = 180 },
				{ kind = "railing", x = 26, z = 187.6, rot = 180 },
				{ kind = "railing", x = 54, z = 187.6, rot = 180 },
				{ kind = "railing", x = 62, z = 187.6, rot = 180 },
				{ kind = "railing", x = 70, z = 187.6, rot = 180 },
				{ kind = "railing", x = 3.4, z = 183, rot = 90 },
				{ kind = "railing", x = 76.6, z = 183, rot = 270 },
			},
		},
		shrubFields = {
			{ -60, -110, 30, 12 }, -- the cloud meadow north-west of the hill
			{ 150, 60, 20, 6 },
			{ -120, 150, 20, 6 },
			{ -120, -290, 32, 12 }, -- a cloud meadow on the north arm
			{ -120, -460, 22, 8 },
			{ 80, -320, 24, 8 },
		},
		flowers = {
			{ -34, 150, 12, 16 }, -- west of the village (the green is paved now)
			{ -100, 40, 20, 18 },
			{ 100, -60, 20, 18 },
		},
		scatterFlowers = 24,
		hideSpots = {
			{ -40, 200, note = "south-west edge of the village" },
			{ -110, 115, note = "on the west road" },
			{ -210, -40, note = "west grove's edge", kinds = { "Toadstool" } },
			{ -60, -120, note = "in the cloud meadow", kinds = {} },
			{ 0, -150, note = "north of the big hill" },
			{ 170, -90, note = "north-east meadow" },
			{ 130, 20, note = "east foot of the big hill" },
			{ -130, -330, note = "north arm" },
			{ 89, -422, note = "far north-east, by the boulders" },
			{ -125, -536, note = "tip of the north arm" },
			{ -242, -208, note = "north-west trees" },
			{ 71, -276, note = "cloud shrubs north of the hill" },
			{ -286, 81, note = "above the Waterfall Cave" },
			{ -186, 223, note = "south-west shore, by the log" },
			{ 119, 146, note = "behind the canal houses" },
			{ -44, -412, note = "by the way to Windmill" },
		},
		-- Small floating islands round Daisy, all off its outer (west) side: the Loop and the plaza
		-- are south, the lake and its hop lanes east.
		subIslands = {
			{ -330, -120, 30, 40 },
			{ -300, 150, 22, -30 },
			{ -300, -420, 35, 60 },
			{ -400, -40, 18, 10 },
			{ -230, -560, 25, 20 },
			{ -420, -250, 25, -25 },
		},
		-- The Waterfall Cave (the Loop's stray nook): a room dug into the west cliff behind the pond's
		-- waterfall, its floor `floor` under the meadow, reached by stone stairs from the meadow.
		cave = {
			room = { x0 = -324, z0 = 32, x1 = -304, z1 = 68 },
			floor = -20,
			height = 12,
			mouth = { z0 = 52, z1 = 68 },
			stairs = { x0 = -304, x1 = -262, z0 = 32, z1 = 40 },
		},
		kinds = { "Bloom", "Toadstool" },
		spawns = 6,
		featureSlots = {
			{
				name = "HeroTreeClimb",
				x = 0,
				z = -20,
				y = 40,
				note = "climb the giant tree's branches: a short mini-obby to a lookout",
			},
			{ name = "CloudMeadowHop", x = -60, z = -120, note = "puff-to-puff hopping over the cloud meadow" },
			{ name = "VillageNPC", x = 40, z = 150, note = "a villager who explains the hunt" },
			{
				name = "UndersideLedges",
				x = -230,
				z = -100,
				y = -10,
				note = "ledges round the underside: a secret nook",
			},
			{ name = "NorthLookout", x = 40, z = -280, note = "a rock lookout on the north point" },
		},
	},

	-- Windmill plateau (Spur): the north arc. Farmland: a big windmill on its hill, a barnyard, an
	-- orchard and a patchwork of wheat fields, with arms running south-west (to its cliff over
	-- Daisy, Layouts.cliffs) and south-east (to Hilltop's cliff). The lake is south. Course spots: the
	-- Spur's terrace (-483, 407) on the cliff's lip; the Summit's gate (424, 163) at the foot of
	-- Hilltop's cliff; the Sky Swing (0, -228) on the north rim; the deposit box (-445, 395).
	Windmill = {
		zone = "Spur",
		title = "Windmill Spur",
		depth = 110,
		lobes = {
			{ 0, 0, 250 },
			{ -245, 80, 190 },
			{ 290, 80, 190 },
			{ 460, 220, 150 },
			{ 120, -230, 70 },
		},
		hills = {
			{ 40, -20, 100, 34 }, -- windmill hill
			{ -140, 140, 50, 16 },
			{ 215, -115, 45, 18 },
			{ -250, 90, 60, 14 },
			{ 330, 90, 50, 12 },
			{ 470, 240, 36, 10 },
		},
		ponds = {
			{ 200, -5, 22, fall = { 320, -300 } },
			{ -150, 60, 14 },
		},
		paths = {
			-- the Spur's terrace along the south-west arm to the barnyard and the windmill hill
			{ { -470, 385 }, { -410, 250 }, { -245, 80 }, { -160, 10 }, { -90, 20 }, { -62, -20 } },
			-- out to the fields, then east along the arm to the Summit's gate
			{ { -62, -20 }, { -20, 60 }, { 40, 82 }, { 112, 140 }, { 200, 140 }, { 290, 80 }, { 418, 160 } },
			-- north to the Sky Swing
			{ { -90, 20 }, { -40, -110 }, { 0, -215 } },
			-- where the drop from Hilltop lands, on the east arm
			{ { 530, 150 }, { 418, 160 } },
		},
		steps = {
			{ from = { -62, -20 }, to = { 20, -20 } },
		},
		buildings = {
			{ kind = "windmill", x = 40, z = -20, rot = 90, scale = 2.5 },
			{ kind = "barn", x = -90, z = -40, rot = 90, scale = 1.5 },
			{ kind = "cottage", x = -60, z = -85, rot = 180, scale = 1.2 },
			{ kind = "cottage", x = -135, z = -60, rot = 270 },
			{ kind = "well", x = -110, z = 10 },
		},
		crops = {
			{ x = 80, z = 110, w = 48, d = 34, rows = 8 },
			{ x = 140, z = 110, w = 36, d = 40, rows = 9 },
			{ x = 80, z = 165, w = 48, d = 34, rows = 8 },
			{ x = 140, z = 170, w = 36, d = 36, rows = 8 },
		},
		haystacks = {
			{ -110, -12 },
			{ -68, -8 },
			{ -122, -32 },
			{ 112, 140 },
			{ 170, 140 },
			{ 112, 84 },
		},
		orchards = {
			{ x = -80, z = -170, rows = 4, cols = 6, spacing = 18 },
		},
		groves = {
			{ 200, -150, 40, 8 },
			{ -80, 230, 40, 8 },
			{ 300, 40, 40, 8, kind = "mixed" },
			{ -330, 230, 40, 8, kind = "mixed" },
		},
		scatterTrees = 30,
		shrubFields = {
			{ -190, -60, 24, 9 },
			{ 230, 120, 20, 6 },
			{ -300, 140, 30, 10 },
			{ 400, 120, 24, 8 },
			{ 0, 210, 26, 8 },
		},
		flowers = {
			{ -170, 110, 20, 16 },
			{ 20, 120, 16, 12 },
			{ -380, 300, 18, 12 },
		},
		scatterFlowers = 26,
		hideSpots = {
			{ -330, 170, note = "south-west arm, near the landing" },
			{ -185, 85, note = "west meadow by the duck pond" },
			{ 20, 125, note = "beside the first field", kinds = { "Bale" } },
			{ 110, 215, note = "south of the fields", kinds = { "Bale" } },
			{ 60, -160, note = "north of the windmill hill" },
			{ -170, -130, note = "west of the orchard", kinds = { "Toadstool" } },
			{ 240, -20, note = "past the pond" },
			{ 350, 190, note = "south-east arm" },
			{ -537, 296, note = "by the way down's landing" },
			{ -350, 347, note = "south meadow" },
			{ -396, 7, note = "west boulders" },
			{ 512, 131, note = "far east trees" },
			{ -486, 139, note = "west rocks" },
			{ 389, 35, note = "east meadow" },
			{ -180, 236, note = "rocks north of the landing" },
			{ 127, -280, note = "north rocks" },
		},
		-- Small floating islands round Windmill, all off its outer (north) side.
		subIslands = {
			{ -300, -200, 30, 50 },
			{ 150, -360, 30, 40 },
			{ 380, -130, 22, -30 },
			{ -460, 0, 28, 40 },
			{ 560, 30, 25, 30 },
			{ -120, -360, 25, -20 },
		},
		kinds = { "Bale", "Toadstool" },
		spawns = 6,
		featureSlots = {
			{
				name = "WindmillBladesRide",
				x = 40,
				z = -20,
				y = 76,
				note = "ride or hop the windmill's turning blades",
			},
			{ name = "BarnLoft", x = -90, z = -40, y = 14, note = "a loft parkour inside the barn" },
			{ name = "HayBaleHop", x = 110, z = 140, note = "a hay-bale hop across the fields" },
			{ name = "OrchardMaze", x = -80, z = -170, note = "a hedge maze or fruit hunt in the orchard" },
		},
	},

	-- Hilltop plateau (Summit): the east leg and the top of the layer. A tall summit hill with a
	-- pavilion on it, the Cloud Castle on its west rim over the lake, a lake, twin waterfalls off the east rim and pine woods, with an arm running
	-- north to its cliff over Windmill (Layouts.cliffs). The cloud lake is west. Course spots: the
	-- Summit's terrace (-173, -506) on the cliff's lip; the deposit box (-145, -484); the Hill Slide
	-- off the south tip (0, 238).
	Hilltop = {
		zone = "Summit",
		title = "Hilltop Summit",
		depth = 130,
		lobes = {
			{ 0, 0, 250 },
			{ -20, -210, 190 },
			{ 190, -170, 70 },
			{ 250, 80, 70 },
		},
		hills = {
			{ 0, -40, 120, 60 }, -- the summit hill, pavilion on top
			{ -170, 120, 50, 20 },
			{ 60, -280, 45, 14 },
			{ -10, -430, 35, 10 },
		},
		ponds = {
			{ 110, 110, 40, fall = { 260, 230 } }, -- the lake
			{ 150, -150, 18, fall = { 330, -250 } }, -- twin falls off the east rim
			{ 200, -90, 16, fall = { 360, -120 } },
		},
		paths = {
			-- the Summit's terrace along the north arm to the ring road
			{ { -160, -490 }, { -80, -360 }, { -20, -210 }, { 0, -175 } },
			-- the ring road round the summit hill
			{
				{ -130, 60 },
				{ -90, -130 },
				{ 0, -175 },
				{ 120, -140 },
				{ 200, 40 },
				{ 170, 190 },
				{ 0, 190 },
				{ -130, 60 },
			},
			-- from the ring road west to the Cloud Castle's ramp
			{ { -112, -40 }, { -146, -40 } },
			-- the summit steps' foot, and on south to the Hill Slide
			{ { 0, 82 }, { 0, 190 }, { 0, 232 } },
		},
		steps = {
			{ from = { 0, 82 }, to = { 0, -22 } },
		},
		trees = {},
		groves = {
			{ -180, -20, 70, 22, kind = "pine" },
			{ -190, -160, 50, 12, kind = "pine" },
			{ 200, -170, 40, 8, kind = "pine" },
			{ 120, -280, 40, 8, kind = "mixed" },
			{ 120, 200, 30, 5 },
			{ -120, -330, 40, 8, kind = "pine" },
		},
		scatterTrees = 26,
		buildings = {
			{ kind = "gazebo", x = 0, z = -40, scale = 2 },
			-- The Summit's landmark: the Cloud Castle on the west (lake) rim, its cloud plinth hanging
			-- over the cliff so it reads from Daisy and the lake (IslandBuilder `castle`). Courtyard
			-- floor 4 over the meadow; gate east, to a path off the ring road; lookout over the lake.
			{ kind = "castle", x = -215, z = -40, y = 4, rot = 270 },
			{ kind = "cottage", x = -60, z = 210, rot = 160 },
		},
		shrubFields = {
			{ -40, 160, 22, 8 },
			{ 150, -40, 22, 7 },
			{ 40, -370, 26, 9 },
			{ -150, -230, 20, 6 },
		},
		flowers = {
			{ 60, 160, 20, 14 },
			{ -130, 40, 20, 14 },
			{ 0, -330, 18, 12 },
		},
		scatterFlowers = 20,
		hideSpots = {
			{ -125, -470, note = "by the landing" },
			{ -90, -280, note = "north arm" },
			{ 60, 140, note = "west shore of the lake" },
			{ 230, -20, note = "east rim" },
			{ 100, -210, note = "between the falls" },
			{ -110, 170, note = "west meadow, by the little hill" }, -- was in the west pines, now the castle
			{ -40, 90, note = "south foot of the summit" },
			{ 130, -60, note = "east foot of the summit" },
			{ -152, -111, note = "by the cloud castle" },
			{ -232, -367, note = "north-west trees" },
			{ 243, -173, note = "east trees, by the log" },
			{ 256, 123, note = "south-east rocks" },
			{ 14, -371, note = "cloud shrubs on the north arm" },
			{ -26, -176, note = "rocks north of the lake" },
			{ -17, -500, note = "tip of the north arm" },
			{ 167, 104, note = "south-east meadow" },
		},
		-- Small floating islands round Hilltop, all off its outer (east and south) side.
		subIslands = {
			{ 330, -160, 25, 30 },
			{ 400, 40, 30, 40 },
			{ 200, -380, 30, 50 },
			{ 150, 330, 25, -20 },
			{ 320, 250, 20, 60 },
		},
		kinds = { "Bloom", "Toadstool" },
		spawns = 6,
		featureSlots = {
			{
				name = "CastleLookout",
				x = -221,
				z = -40,
				y = 54,
				note = "the castle keep's lookout balcony: a rare-spawn perch over the lake",
			},
			{ name = "LakeIsland", x = 110, z = 110, note = "stepping stones across the lake" },
			{ name = "TwinFallsCave", x = 300, z = -180, y = -12, note = "a cave behind the twin falls" },
			{ name = "PineWoodsObby", x = -180, z = -20, note = "a log-and-stump run through the pines" },
		},
	},
}

-- Layer 2, layout B "Terraced Kite Town" (Layouts.Layer2): one island in five stacked tiers. The
-- tiers' outlines and centers are worked out in Layouts from the course (each rim runs through the
-- ledge on its lip; Layouts.Layer2.islandLobes, world coordinates, `down` = cliff down to the tier
-- below), and so are the hiding spots (Layouts.Layer2.hideSpots). This table is each tier's look.
-- The hunt islands: Town (Loop), TerraceHigh (Spur), Peak (Summit); the other tiers are part of a
-- zone's climb (GrayboxBuilder gives them route zones and checkpoint volumes too).
Islands.Layer2 = {
	Town = {
		zone = "Loop",
		title = "Kite Town",
		depth = 140,
		spawns = 6,
		kinds = { "Basket", "Pinwheel" },
		dryingLines = true,
	},
	TerraceLow = { title = "Upper Town", depth = 70, spawns = 0 },
	TerraceHigh = { zone = "Spur", title = "Upper Terrace", depth = 80, spawns = 6, kinds = { "KitePost", "Pinwheel" } },
	Shoulders = { title = "Kite Field and Sail Loft", depth = 80, spawns = 0 },
	Peak = { zone = "Summit", title = "The Peak", depth = 210, spawns = 4, kinds = { "KitePost" }, cap = "rock" },
}

-- Layer 3, Rainbow Rafters (Layouts.Layer3): the ring round the mirror lake, the dye terrace and the
-- prism garden on it, and the Cloud Loft on the rainbow's crown. The layout works out the outlines
-- and the hiding spots; the look is RafterBuilder's (the loft is parts, not terrain).
Islands.Layer3 = {
	Shore = { zone = "Loop", title = "Mirror Lake", depth = 110, spawns = 6, kinds = { "Puddle", "Barrel" } },
	Terrace = { title = "Dye Terrace", depth = 60, spawns = 0 },
	Garden = { zone = "Spur", title = "Prism Garden", depth = 70, spawns = 6, kinds = { "Brolly", "Barrel" } },
	Loft = { zone = "Summit", title = "Cloud Loft", depth = 0, spawns = 4, kinds = { "Brolly" } },
}

-- Layer 4, Thunder Shelf (Layouts.Layer4): the meadow round the Great Kettle, the cellar terrace and
-- the jar garden on it, and the thunderhead over the kettle's steam. The look is ThunderBuilder's (the
-- thunderhead is parts, not terrain).
Islands.Layer4 = {
	Moss = { zone = "Loop", title = "Kettle Meadow", depth = 110, spawns = 6, kinds = { "Drum", "Kettle" } },
	Cellar = { title = "The Cellar", depth = 60, spawns = 0 },
	Rack = { zone = "Spur", title = "Jar Garden", depth = 70, spawns = 6, kinds = { "StormJar", "Kettle" } },
	Anvil = { zone = "Summit", title = "The Thunderhead", depth = 0, spawns = 4, kinds = { "StormJar", "Drum" } },
}

-- The islands of a layer in zone order (Loop, Spur, Summit); the sky layers' are their tiers, bottom up.
Islands.Order = {
	Layer1 = { "Daisy", "Windmill", "Hilltop" },
	Layer2 = { "Town", "TerraceLow", "TerraceHigh", "Shoulders", "Peak" },
	Layer3 = { "Shore", "Terrace", "Garden", "Loft" },
	Layer4 = { "Moss", "Cellar", "Rack", "Anvil" },
}

local function moved(point, cx: number, cz: number)
	local copy = table.clone(point)
	copy[1] += cx
	copy[2] += cz
	return copy
end

local function movedSpec(spec, cx: number, cz: number, top: number)
	local copy = table.clone(spec)
	copy.x += cx
	copy.z += cz
	if copy.y then
		copy.y += top
	end
	return copy
end

-- An island in world coordinates: every x, z moved by its center from Layouts, `top` set, and the
-- `y` fields (studs over the meadow) made absolute. Sub-islands get an absolute `top`.
function Islands.placed(layerKey: string, name: string)
	local island = Islands[layerKey][name]
	assert(island, "no island " .. tostring(name))
	local center = Layouts[layerKey].islandCenters[name]
	local cx, cz, top = center.X, center.Z, center.Y
	local out = table.clone(island)
	out.name = name
	out.center = center
	out.top = top
	local function list(key, fn)
		if island[key] then
			local result = {}
			for i, item in island[key] do
				result[i] = fn(item)
			end
			out[key] = result
		end
	end
	local function point(item)
		local copy = moved(item, cx, cz)
		if copy.y then
			copy.y += top
		end
		if copy.fall then
			copy.fall = moved(copy.fall, cx, cz)
		end
		return copy
	end
	local function spec(item)
		return movedSpec(item, cx, cz, top)
	end
	for _, key in
		{
			"lobes",
			"hills",
			"ponds",
			"trees",
			"groves",
			"shrubFields",
			"flowers",
			"hideSpots",
			"haystacks",
			"subIslands",
		}
	do
		list(key, point)
	end
	for _, key in { "buildings", "crops", "orchards", "featureSlots" } do
		list(key, spec)
	end
	-- The canal village (Daisy): rectangles and specs moved like everything else.
	if island.village then
		local v = island.village
		local function rect(r)
			local copy = table.clone(r)
			copy.x0 += cx
			copy.x1 += cx
			copy.z0 += cz
			copy.z1 += cz
			return copy
		end
		local placedVillage = {}
		placedVillage.square = v.square and rect(v.square)
		placedVillage.canals = {}
		for i, c in v.canals or {} do
			placedVillage.canals[i] = rect(c)
		end
		placedVillage.rows = {}
		for i, r in v.rows or {} do
			placedVillage.rows[i] = spec(r)
		end
		placedVillage.props = {}
		for i, p in v.props or {} do
			placedVillage.props[i] = spec(p)
		end
		out.village = placedVillage
	end
	list("paths", function(line)
		local result = {}
		for i, p in line do
			result[i] = moved(p, cx, cz)
		end
		return result
	end)
	list("steps", function(s)
		return { from = moved(s.from, cx, cz), to = moved(s.to, cx, cz) }
	end)
	-- The cliffs this island ends in (Layouts.Layer<n>.cliffs, world coordinates): lobes of solid
	-- rock down to the lower plateau's meadow, `down` studs.
	local layout = Layouts[layerKey]
	out.lobes = out.lobes or {}
	-- Outlines worked out by the layout (layer 2's tiers), already in world coordinates.
	for _, lobe in (layout.islandLobes and layout.islandLobes[name]) or {} do
		table.insert(out.lobes, table.clone(lobe))
	end
	-- Layer 2's tiers: the rock of every tier above this one (keeps scenery out of it).
	if layout.islandLobes and layout.tiers then
		out.rockAbove = {}
		for other, lobes in layout.islandLobes do
			if layout.tiers[other] > top then
				for _, lobe in lobes do
					table.insert(out.rockAbove, lobe)
				end
			end
		end
	end
	if not island.hideSpots and layout.hideSpots and layout.hideSpots[name] then
		out.hideSpots = table.clone(layout.hideSpots[name])
	end
	for _, cliff in layout.cliffs or {} do
		if cliff.upper == name then
			table.insert(out.lobes, { cliff.x, cliff.z, cliff.r, down = cliff.down, cliff = true })
		end
	end
	if island.cave then
		local function rect(r)
			local copy = table.clone(r)
			for _, k in { "x0", "x1" } do
				if copy[k] then
					copy[k] += cx
				end
			end
			for _, k in { "z0", "z1" } do
				if copy[k] then
					copy[k] += cz
				end
			end
			return copy
		end
		local cave = table.clone(island.cave)
		cave.room = rect(cave.room)
		cave.mouth = rect(cave.mouth)
		cave.stairs = rect(cave.stairs)
		out.cave = cave
	end
	out.keepClear = layout.keepClear or {}
	-- A sub-island's meadow height, on the 4-stud grid like every island top.
	for _, sub in out.subIslands or {} do
		sub.top = math.floor((top + sub[4]) / 4 + 0.5) * 4
	end
	return out
end

return Islands
