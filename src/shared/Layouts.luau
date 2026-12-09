--[[
	Layouts: the course geometry of each layer as data. GrayboxBuilder (server, Studio-only) builds
	the parts from it, and the Studio test bots (client) read it to know where to walk and jump.
	Coordinates are studs. `top` values and path point heights are absolute (y), already offset by
	the layer's base height from Config.World.

	Pads: x, z are the center; sx, sz the footprint. Both layers' pads float (stepping stones in the
	sky); layer 1's islands themselves are in Islands.luau. The builder's audits measure the gaps from the built parts
	(docs/jump-measurements.md bands), so the numbers in comments here are design intent only.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local ObbyKit = require(ReplicatedStorage.Shared.ObbyKit)

local Layouts = {}

local B1 = Config.World.Layers[1].baseY
local B2 = Config.World.Layers[2].baseY

local function v(x, y, z)
	return Vector3.new(x, y, z)
end

-- Layer 1: Meadow Hills, three sky islands north of the plaza ---------------------------------------
--
-- Since 2026-12-09 layer 1 is three big floating islands, one per zone, joined by the obby stages
-- (docs/sky-islands-layer1.md). The islands themselves are terrain and props built by
-- IslandBuilder from Islands.Layer1; this table is the course: the stepping stones, the stone
-- terraces and gates where the course meets each island, the ways down, and the volumes.
--
--   Daisy Loop island     top 20, just north of the plaza. The Loop's stones climb its west side
--                         from a start pad by the plaza; you land on its west terrace.
--   Windmill Spur island  top 36, north beyond the plot ring. The Spur's stones leave the Daisy
--                         island's north gate and cross the ring between plot 1 and plot 2.
--   Hilltop Summit island top 52, north-west. The Summit's stones leave the Windmill island's west
--                         gate.
--
-- Pads float (style "float"): stepping stones in the air, with a rock underside added by the
-- IslandBuilder dressing. Each island is its zone's spawn ledge: the terrace where the course lands
-- is the checkpoint, and the critters hide anywhere on the island (hiding spots in Islands).

Layouts.Layer1 = {
	index = 1,
	folder = "Layer1_MeadowHills",
	base = B1,
	style = "float",
	species = "Puff",
	-- The Loop (Daisy Loop): start pad by the plaza, west, then north up the Daisy island's west
	-- side, and a last step east onto its terrace. Safe band throughout (gaps 3-3.5, rises 3-3.5).
	climb = {
		{ name = "Climb00_Start", x = -30, z = -36, sx = 12, sz = 12, top = B1 + 1, color = "start" },
		{ name = "Climb01", x = -43.5, z = -36, sx = 8, sz = 8, top = B1 + 4, color = "climb" },
		{ name = "Climb02", x = -55, z = -36, sx = 8, sz = 8, top = B1 + 7, color = "climb" },
		{ name = "Climb03", x = -55, z = -47.5, sx = 8, sz = 8, top = B1 + 10, color = "climb" },
		{ name = "Climb04", x = -55, z = -59, sx = 8, sz = 8, top = B1 + 13, color = "climb" },
		-- The twist: a smaller pad and the route turns east.
		{ name = "Climb05_Twist", x = -55, z = -69.5, sx = 6, sz = 6, top = B1 + 16.5, color = "twist" },
		-- The Daisy island's west terrace: the Loop's spawn ledge (checkpoint).
		{ name = "Climb06_CritterLedge", x = -43, z = -69.5, sx = 12, sz = 14, top = B1 + 20, color = "terrace" },
	},
	-- Stone gates on the islands' rims where a stage or a way down leaves. Flush with the island.
	gates = {
		{ name = "DaisyNorthGate", x = 24, z = -124, sx = 10, sz = 8, top = B1 + 20, color = "terrace" },
		{ name = "DaisyEastGate", x = 46, z = -82, sx = 8, sz = 8, top = B1 + 20, color = "terrace" },
		{ name = "WindmillWestGate", x = 6, z = -246, sx = 8, sz = 10, top = B1 + 36, color = "terrace" },
	},
	-- The safe path home: off the Daisy island's south-east rim, east along its south face, then a
	-- long ramp south down to the ground east of the plaza. Ramps 13° at most; about 110 studs.
	safePath = {
		width = 6,
		lipHeight = 1,
		points = {
			v(14, B1 + 20, -52), -- on the island
			v(14, B1 + 20, -42), -- off the rim
			v(50, B1 + 12, -42),
			v(60, B1 + 12, -42),
			v(60, B1 + 0, 10), -- ground, east of the plaza
		},
	},
	safeLane = { v(60, B1, 10), v(28.5, B1, 7) },
	-- The fast drop: off the island's east gate, three jumps DOWN over 6-stud gaps onto 4x4 pads
	-- (Standard band), then an 8x8 exit pad onto the ground.
	fastStart = "DaisyEastGate",
	fastDrop = {
		{ name = "Fast01", x = 58, z = -82, sx = 4, sz = 4, top = B1 + 16 },
		{ name = "Fast02", x = 68, z = -82, sx = 4, sz = 4, top = B1 + 11 },
		{ name = "Fast03", x = 78, z = -82, sx = 4, sz = 4, top = B1 + 6 },
		{ name = "Fast04_Exit", x = 90, z = -82, sx = 8, sz = 8, top = B1 + 2 },
	},
	fastLane = { v(90, B1, -77), v(24, B1, -18) },
	safeArch = { v(10.5, B1 + 20, -48), v(17.5, B1 + 20, -48) },
	fastArch = { v(50, B1 + 20, -85.5), v(50, B1 + 20, -78.5) },
	-- Spawns hide on the island, not on the ledge: see Islands.Layer1 (hiding spots).
	spawnOffsets = {},
	-- Catch clouds (min, max corners), on the ground: under the Daisy island, the Loop's stones, the
	-- fast drop and the Spur's stones (the gap between plot 1 and plot 2's pen, x 14..34), and the
	-- cloud sea north of the plot ring under the other two islands and the Summit. They leave out
	-- the plaza, the start pad and Climb01, the fast drop's exit pad, the safe path's last leg, the
	-- plots and their pens, and the strip the Spur's way down crosses over plot 2's pen (a fall
	-- there lands on hub ground, which is home anyway).
	catchClouds = {
		{ name = "CatchCloud_Daisy", min = v(-48, B1 - 6, -130), max = v(50, B1 + 3.8, -50) },
		{ name = "CatchCloud_LoopStones", min = v(-64, B1 - 6, -78), max = v(-48, B1 + 3.8, -42) },
		{ name = "CatchCloud_Fast", min = v(50, B1 - 6, -90), max = v(82, B1 + 3.8, -74) },
		{ name = "CatchCloud_SpurStones", min = v(14, B1 - 6, -192), max = v(34, B1 + 3.8, -130) },
		{ name = "CatchCloud_Sea", min = v(-200, B1 - 6, -330), max = v(140, B1 + 3.8, -192) },
	},
}

-- Layer 1's three zones (design-plan.md §4 "Zones: three per layer"). One linear course: the Loop
-- climbs onto the Daisy island; the Spur leaves its north gate for the Windmill island; the Summit
-- leaves the Windmill island's west gate for the Hilltop island. Built from ObbyKit pieces, so a
-- band swap is a one-word change here. Every island terrace and rest pad is a checkpoint.
--
-- Bands (layer 1): the Loop is Safe; the Spur mixes Safe and Standard (4 of its 7 jumps are
-- Standard); the Summit is Standard throughout, and no Tight jump.
--
-- Ways down: each upper island has a one-way walkway back toward the island below, ending in a
-- 13-stud drop onto it. The Daisy island has the safe path and the fast drop. A drop is higher than
-- any jump, so no walkway is a way up.
do
	local layout = Layouts.Layer1
	local climb = layout.climb
	local loopLedge = climb[#climb]
	loopLedge.checkpoint = true
	loopLedge.zone = "Loop"
	local gates = {}
	for _, gate in layout.gates do
		gates[gate.name] = gate
	end

	-- Spur (Windmill Spur): north off the Daisy island's north gate, rest pad after the first jump.
	local spur = ObbyKit.course(gates.DaisyNorthGate, "Spur")
	spur.jump("Spur01", "N", "Standard", 2)
	spur.rest("Spur02_Rest", "N", "Safe", 2.5, { size = { 8, 8 } })
	spur.jump("Spur03", "N", "Standard", 2.5)
	spur.jump("Spur04", "N", "Standard", 2)
	spur.jump("Spur05", "N", "Safe", 2.5, { size = { 6, 6 } })
	spur.jump("Spur06", "N", "Standard", 2.5)
	local spurLedge = spur.ledge("Spur07_SpawnLedge", "N", "Safe", 2, { size = { 12, 10 }, color = "terrace" })

	-- Summit (Hilltop Summit): west off the Windmill island's west gate, Standard throughout, rest
	-- pad in the middle.
	local summit = ObbyKit.course(gates.WindmillWestGate, "Summit")
	summit.jump("Summit01", "W", "Standard", 2.5)
	summit.jump("Summit02", "W", "Standard", 2.5)
	summit.jump("Summit03", "W", "Standard", 2)
	summit.rest("Summit04_Rest", "W", "Standard", 2, { size = { 6, 6 } })
	summit.jump("Summit05", "W", "Standard", 2.5)
	summit.jump("Summit06", "W", "Standard", 2.5)
	local summitLedge =
		summit.ledge("Summit07_SpawnLedge", "W", "Standard", 2, { size = { 10, 12 }, color = "terrace" })

	-- The Loop's stray nook: a wide Safe pad beside Climb03, west, no detour.
	local loopNook = ObbyKit.nook("Loop_Nook", climb[4], "W", "Loop")

	local function walkway(name, ledge, points, dropTo)
		return {
			name = name,
			from = ledge.name,
			top = ledge.top,
			width = 6,
			lipHeight = 1,
			points = points,
			dropTo = dropTo,
		}
	end

	layout.zones = {
		{
			name = "Loop",
			title = "Daisy Loop",
			island = "Daisy",
			pips = 1,
			color = "loopArch",
			pads = {}, -- the Loop's pads are layout.climb
			ledge = loopLedge,
			nooks = { loopNook },
		},
		{
			name = "Spur",
			title = "Windmill Spur",
			island = "Windmill",
			pips = 2,
			color = "spurArch",
			pads = spur.pads,
			ledge = spurLedge,
			nooks = { spur.pads[2] },
			-- Starts under an arch on the Daisy north gate's outer edge.
			arch = { v(20.5, B1 + 20, -128), v(27.5, B1 + 20, -128) },
			-- Way down: south from the Windmill island over the plot ring (10+ studs east of the
			-- Spur's stones), then west over the Daisy island; walk off its end and drop 13.
			wayDown = walkway("SpurWayDown", spurLedge, {
				v(40, B1 + 36, -214),
				v(40, B1 + 33, -118),
				v(30, B1 + 33, -118),
			}, v(26, B1 + 20, -118)),
			wayDownArch = { v(36.5, B1 + 36, -214), v(43.5, B1 + 36, -214) },
			wayDownText = "to Daisy island: safe path or fast drop",
		},
		{
			name = "Summit",
			title = "Hilltop Summit",
			island = "Hilltop",
			pips = 3,
			color = "summitArch",
			pads = summit.pads,
			ledge = summitLedge,
			nooks = { summit.pads[4] },
			arch = { v(2, B1 + 36, -249.5), v(2, B1 + 36, -242.5) },
			-- Way down: east from the Hilltop island, 20+ studs south of the Summit's stones, over
			-- the Windmill island; walk off its end and drop 13.
			wayDown = walkway("SummitWayDown", summitLedge, {
				v(-100, B1 + 52, -272),
				v(22, B1 + 49, -272),
			}, v(28, B1 + 36, -272)),
			wayDownArch = { v(-100, B1 + 52, -275.5), v(-100, B1 + 52, -268.5) },
			wayDownText = "to Windmill island, then Daisy island",
		},
	}
	-- The Loop's entry arch over the start pad's west edge, and the zone board beside it.
	layout.zones[1].arch = { v(-36, climb[1].top, -39.5), v(-36, climb[1].top, -32.5) }
	layout.zoneBoard = { x = -14, z = -36, top = B1 }
end

-- Layer 2: Kite Cliffs, floating at Config.World.Layers[2].baseY above the plaza ---------------------

-- Layer 2 opens with an easy run of jumps off the Sky Spring's landing ledge, then introduces a truss
-- climb on its own (a safe pad below, a big landing on top, no jump-offs from it), then a combo
-- (jump, turn, jump), the hardest jump (gap 4, +4, 5x5) at ~80% of the way, and an easy finish onto
-- the critter ledge. Safe band throughout (gaps 3-4.5, rises at most 4, landings 5x5 or bigger).
Layouts.Layer2 = {
	index = 2,
	folder = "Layer2_KiteCliffs",
	base = B2,
	style = "float",
	species = "Flitwing",
	-- Where a full Sky Spring launch lands (SkySpringService), and where the catch cloud returns you.
	landing = { name = "LandingLedge", x = -18, z = -22, sx = 16, sz = 12, top = B2 },
	-- The landing ledge, a bridge east, and the Home deck where both ways down end.
	bridge = { name = "Bridge", x = -4, z = -22, sx = 12, sz = 6, top = B2 },
	deck = { name = "HomeDeck", x = 14, z = -22, sx = 24, sz = 14, top = B2 },
	homeCloud = { name = "HomeCloud", x = 14, z = -22, sx = 8, sz = 8, top = B2 + 0.6 },
	-- Below the threshold, a launch falls short onto this cloud (ShortfallMax + 20 below the ledge).
	shortfallCloud = { x = -18, z = -26, sx = 40, sz = 40 },
	climb = {
		{ name = "C1", x = -18, z = -34, sx = 6, sz = 6, top = B2 + 2, color = "climb" },
		{ name = "C2", x = -18, z = -43, sx = 6, sz = 6, top = B2 + 4, color = "climb" },
		{ name = "C3", x = -18, z = -52, sx = 6, sz = 6, top = B2 + 6, color = "climb" },
		{ name = "TrussPad", x = -18, z = -63, sx = 10, sz = 10, top = B2 + 7, color = "start" },
		-- The truss's top: a 16-stud cliff whose south face carries the truss.
		{
			name = "TrussTop",
			x = -18,
			z = -75,
			sx = 14,
			sz = 14,
			top = B2 + 23,
			bottom = B2 + 4,
			color = "cliff",
			truss = true,
		},
		{ name = "K1", x = -4, z = -75, sx = 6, sz = 6, top = B2 + 26, color = "climb" },
		{ name = "K2", x = -4, z = -85, sx = 6, sz = 6, top = B2 + 29, color = "climb" },
		{ name = "K3", x = 6, z = -85, sx = 5, sz = 5, top = B2 + 31, color = "climb" },
		-- The hardest jump: gap 4, +4, onto 5x5.
		{ name = "K4_Hard", x = 15, z = -85, sx = 5, sz = 5, top = B2 + 35, color = "twist" },
		{ name = "CritterLedge", x = 28.5, z = -85, sx = 16, sz = 12, top = B2 + 36, color = "ledge" },
	},
	-- The truss: on the TrussPad, against TrussTop's south face. Climbed by walking into it.
	truss = { name = "Truss", x = -18, z = -67, bottom = B2 + 7, top = B2 + 23 },
	-- An optional skill ledge (Tight band: a flat 7.5-stud gap) north of the critter ledge, with one
	-- spawn marker for better rare odds later (attribute SkillLedge = true).
	skillLedge = { name = "SkillLedge", x = 28.5, z = -101, sx = 5, sz = 5, top = B2 + 36, color = "twist" },
	-- Safe path: switchbacks east of the ledge, then a walkway west to the Home deck. 16+ studs from
	-- the fast drop. Ramps 16° or less. About 208 studs, ~3x the fast drop's time.
	safePath = {
		width = 6,
		lipHeight = 1,
		points = {
			v(36.5, B2 + 36, -85), -- the critter ledge's east edge
			v(46, B2 + 36, -85),
			v(46, B2 + 26, -50),
			v(57, B2 + 26, -50),
			v(57, B2 + 16, -85),
			v(68, B2 + 16, -85),
			v(68, B2 + 6, -50),
			v(68, B2 + 3, -22),
			v(26, B2 + 0, -22), -- the Home deck's east edge
		},
	},
	-- Fast drop: south off the ledge, five jumps DOWN, 5 studs each, over 6-stud gaps onto 4x4 pads
	-- (Standard band; a -5 jump reaches 10.5), then a step off the last pad down onto the Home deck.
	fastDrop = {
		{ name = "Fast01", x = 24, z = -71, sx = 4, sz = 4, top = B2 + 31 },
		{ name = "Fast02", x = 24, z = -61, sx = 4, sz = 4, top = B2 + 26 },
		{ name = "Fast03", x = 24, z = -51, sx = 4, sz = 4, top = B2 + 21 },
		{ name = "Fast04", x = 24, z = -41, sx = 4, sz = 4, top = B2 + 16 },
		{ name = "Fast05", x = 24, z = -31, sx = 4, sz = 4, top = B2 + 11 },
	},
	safeArch = { v(36.2, B2 + 36, -88.5), v(36.2, B2 + 36, -81.5) },
	fastArch = { v(20.5, B2 + 36, -79.2), v(27.5, B2 + 36, -79.2) },
	spawnOffsets = { v(-4, 0, 3), v(1, 0, -3), v(5, 0, 3) },
	-- Catch clouds under the layer: the CatchCloud volume (drop rule) from 60 to 8 below the base,
	-- and a soft cloud floor 50 below that returns you to the landing ledge. They leave out the Sky
	-- Spring's flight column and the fall-short descent (x < -6, z > -32).
	catchClouds = {
		{ name = "CatchCloud_North", min = v(-32, B2 - 60, -118), max = v(88, B2 - 8, -32) },
		{ name = "CatchCloud_South", min = v(-6, B2 - 60, -32), max = v(88, B2 - 8, -8) },
	},
	returnCloudTop = B2 - 50,
}

return Layouts
