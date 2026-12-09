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

-- Layer 1: Meadow Hills, three big sky islands north of the plaza -----------------------------------
--
-- Layer 1 is three floating islands, one per zone, each about 500 studs across, stacked 200 studs
-- apart in height (docs/sky-islands-layer1.md). The islands themselves (terrain and props) are
-- built by IslandBuilder from Islands.Layer1; this table is the course: the Loop's stepping
-- stones, the stone terraces and gates on each island's rim, the ways down, and the volumes. The
-- island centers are worked out here (`islandCenters`): Daisy's from where the Loop lands, the
-- others from Daisy's.
--
--   Daisy island (Loop)     top 24, north of the plot ring. The Loop's stones run east along its
--                           south cliff from a start pad just past plot 1, then step onto its
--                           south terrace.
--   Windmill island (Spur)  top 224, east of Daisy. Its stage will climb from Daisy's east gate
--                           to its west terrace (not built yet: Connor is designing it).
--   Hilltop island (Summit) top 424, north of Windmill. Its stage will climb from Windmill's north
--                           gate to its south terrace (not built yet).
--
-- Pads float (style "float"), with a rock underside added by IslandBuilder. Each island is its
-- zone's spawn ledge: its landing terrace is the checkpoint, and the critters hide anywhere on the
-- island (hiding spots in Islands).

local ISLAND_RADIUS = 250 -- each island's main lobe (Islands: lobes[1]); bumps take it past 500 across
-- A terrace or gate sits this far into the island's rim, the rest sticks out over the edge.
local RIM_OVERLAP = 3
-- How much higher each island is than the one below it.
local ISLAND_RISE = 200
-- Rows in the Loop's switchback (8 stones, 24 studs up each): Daisy's top is 1 + 3 * (8 * rows + 1).
local LOOP_ROWS = 4

Layouts.Layer1 = {
	index = 1,
	folder = "Layer1_MeadowHills",
	base = B1,
	style = "float",
	species = "Puff",
	islandRadius = ISLAND_RADIUS,
	climb = {}, -- built below: the Loop's switchback
	spawnOffsets = {},
}

do
	local layout = Layouts.Layer1
	local climb = layout.climb

	-- The Loop (Daisy Loop): a tall switchback up Daisy's south cliff. From a start pad just north
	-- of the plot ring, rows of 8 stones run east and west, each row 11.5 studs from the last and
	-- every stone 3 up (Safe band: gaps 3.5, rises 3), so the climb goes up 4 rows (96 studs) in
	-- one 90-stud-wide strip. The last stone of each row is a rest pad and a checkpoint. A smaller
	-- twist stone at the top turns north, then a flat step onto Daisy's south terrace.
	table.insert(climb, { name = "Climb00_Start", x = -60, z = -190, sx = 12, sz = 12, top = B1 + 1, color = "start" })
	local rowZ = { -190, -178.5 }
	local n = 0
	for row = 1, LOOP_ROWS do
		for k = 1, 8 do
			n += 1
			local col = if row % 2 == 1 then k else 9 - k
			local rest = k == 8 and row < LOOP_ROWS
			table.insert(climb, {
				name = string.format("Climb%02d%s", n, if rest then "_Rest" else ""),
				x = -46.5 + (col - 1) * 11.5,
				z = rowZ[(row - 1) % 2 + 1],
				sx = 8,
				sz = 8,
				top = B1 + 1 + 3 * n,
				color = if rest then "rest" else "climb",
				checkpoint = rest or nil,
				zone = if rest then "Loop" else nil,
			})
		end
	end
	-- The twist: smaller, right above the first stone, and the route turns north.
	n += 1
	table.insert(climb, {
		name = string.format("Climb%02d_Twist", n),
		x = -46.5,
		z = -190,
		sx = 6,
		sz = 6,
		top = B1 + 1 + 3 * n,
		color = "twist",
	})
	-- Daisy's south terrace: the Loop's spawn ledge (checkpoint), level with the twist.
	table.insert(climb, {
		name = "ClimbTop_CritterLedge",
		x = -46.5,
		z = -202,
		sx = 12,
		sz = 12,
		top = B1 + 1 + 3 * n,
		color = "terrace",
	})
	local loopLedge = climb[#climb]
	loopLedge.checkpoint = true
	loopLedge.zone = "Loop"
	local R = ISLAND_RADIUS

	-- Daisy: its rim passes through the terrace's inner part.
	local daisyZ = (loopLedge.z - loopLedge.sz / 2 + RIM_OVERLAP) - math.sqrt(R * R - loopLedge.x ^ 2)
	local daisy = v(0, loopLedge.top, daisyZ)
	local function rimZ(center, x, side) -- z of the rim at x (side -1 north, +1 south)
		return center.Z + side * math.sqrt(R * R - (x - center.X) ^ 2)
	end

	local daisyEastGate = {
		name = "DaisyEastGate",
		x = daisy.X + R + 5 - RIM_OVERLAP,
		z = daisy.Z,
		sx = 10,
		sz = 10,
		top = daisy.Y,
		color = "terrace",
	}
	local daisyFastGate = {
		name = "DaisySouthGate",
		x = 100,
		z = rimZ(daisy, 100, 1) + 4 - RIM_OVERLAP,
		sx = 8,
		sz = 8,
		top = daisy.Y,
		color = "terrace",
	}

	-- Windmill and Hilltop are much higher than the island below (200 studs each, Connor
	-- 2026-12-09). The stages that will climb up to them aren't built yet (Connor is designing
	-- them): for now each island has its landing terrace (the zone's spawn ledge and checkpoint)
	-- facing the island below, and the lower island has a stone gate where the stage will start.
	local windmill = v(daisy.X + 615, daisy.Y + ISLAND_RISE, daisy.Z)
	local hilltop = v(windmill.X, windmill.Y + ISLAND_RISE, windmill.Z - 630)

	local windmillNorthGate = {
		name = "WindmillNorthGate",
		x = windmill.X,
		z = windmill.Z - R - 5 + RIM_OVERLAP,
		sx = 10,
		sz = 10,
		top = windmill.Y,
		color = "terrace",
	}
	-- The landing terraces: on the rim facing the island below, like the Loop's.
	local spurLedge = {
		name = "SpurLedge",
		x = windmill.X - R - 6 + RIM_OVERLAP,
		z = windmill.Z,
		sx = 12,
		sz = 12,
		top = windmill.Y,
		color = "terrace",
		checkpoint = true,
		zone = "Spur",
	}
	local summitLedge = {
		name = "SummitLedge",
		x = hilltop.X,
		z = hilltop.Z + R + 6 - RIM_OVERLAP,
		sx = 12,
		sz = 12,
		top = hilltop.Y,
		color = "terrace",
		checkpoint = true,
		zone = "Summit",
	}
	-- Until the stages exist, a stray waits on the meadow a little way in from each terrace.
	local function islandNook(name, ledge, dx, dz)
		return { name = name, x = ledge.x + dx, z = ledge.z + dz, sx = 6, sz = 6, top = ledge.top, onIsland = true }
	end
	local spurNook = islandNook("Spur_Nook", spurLedge, 30, -24)
	local summitNook = islandNook("Summit_Nook", summitLedge, 24, -30)

	layout.islandCenters = { Daisy = daisy, Windmill = windmill, Hilltop = hilltop }
	layout.gates = { daisyEastGate, daisyFastGate, windmillNorthGate }

	-- The safe path home: off Daisy's south rim at x 160, a bridge sloping gently south over the
	-- plot ring's edge, ending 92 studs over the hub ground: walk off and drop home. The drop is a
	-- route zone (`homeDrops`), so a carried critter rides down with you. (Daisy is 100 up: a ramp
	-- all the way down would be over 400 studs long.)
	local safeStartZ = rimZ(daisy, 160, 1) - 6
	layout.safePath = {
		width = 6,
		lipHeight = 1,
		points = {
			v(160, daisy.Y, safeStartZ),
			v(160, daisy.Y, safeStartZ + 12),
			v(160, daisy.Y - 8, -156),
		},
	}
	layout.safeLane = { v(160, B1, -150), v(24, B1, -18) }
	-- The fast drop: off Daisy's south gate, four jumps DOWN over 6-stud gaps onto 4x4 pads
	-- (Standard band), then an 8x8 exit pad over the hub's edge: step off it and drop home.
	layout.fastStart = "DaisySouthGate"
	local f = daisyFastGate.z + daisyFastGate.sz / 2
	local d = daisy.Y
	layout.fastDrop = {
		{ name = "Fast01", x = 100, z = f + 8, sx = 4, sz = 4, top = d - 4 },
		{ name = "Fast02", x = 100, z = f + 18, sx = 4, sz = 4, top = d - 9 },
		{ name = "Fast03", x = 100, z = f + 28, sx = 4, sz = 4, top = d - 14 },
		{ name = "Fast04", x = 100, z = f + 38, sx = 4, sz = 4, top = d - 19 },
		{ name = "Fast05_Exit", x = 100, z = f + 50, sx = 8, sz = 8, top = d - 22 },
	}
	local exit = layout.fastDrop[#layout.fastDrop]
	layout.fastLane = { v(100, B1, exit.z + 4), v(17, B1, -25) }
	-- The drops home (min, max corners): under the safe path's end and the fast drop's exit pad,
	-- down to the hub ground.
	layout.homeDrops = {
		{ name = "SafePathDrop", min = v(155, B1 - 3, -164), max = v(165, d + 4, -148) },
		{ name = "FastDropDrop", min = v(95, B1 - 3, exit.z - 5), max = v(105, exit.top + 10, exit.z + 9) },
	}
	layout.safeArch = { v(156.5, daisy.Y, safeStartZ + 6), v(163.5, daisy.Y, safeStartZ + 6) }
	layout.fastArch = { v(96.5, daisy.Y, f), v(103.5, daisy.Y, f) }

	-- Catch clouds (min, max corners), low over the ground (the sea's top is 3.8): one sea under
	-- all three islands and the gaps between them, plus strips under the Loop's stones (not the start
	-- pad) and the fast drop's lower jumps (not its exit pad). The sea reaches 200 studs past each
	-- island's main body (its rim bumps reach 90), so no jump off a rim clears it; past the hub's
	-- Baseplate its floor is the only floor. The safe path's last leg and the ground inside the plot
	-- ring stay clear.
	layout.catchClouds = {
		{
			name = "CatchCloud_Sea",
			min = v(daisy.X - R - 200, B1 - 6, hilltop.Z - R - 200),
			max = v(windmill.X + R + 200, B1 + 3.8, -200),
		},
		{ name = "CatchCloud_LoopStones", min = v(-52, B1 - 6, -200), max = v(40, B1 + 3.8, -171) },
		{ name = "CatchCloud_Fast", min = v(94, B1 - 6, -230), max = v(106, B1 + 3.8, exit.z - 5) },
	}

	-- The Loop's stray nook: a wide Safe pad beside Climb03, south, no detour.
	local loopNook = islandNook("Loop_Nook", loopLedge, 30, -30)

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

	-- Ways down: a long, nearly flat wooden bridge off each upper island, 60 studs clear of where
	-- its stage will climb, out over the island below. Walk off its end and drop about 200 studs
	-- onto it (the drop is a route zone, so a carried critter rides down with you).
	local spurBridgeZ = daisy.Z + 60
	local spurFrom = windmill.X - math.sqrt(R * R - 60 ^ 2) + 10
	local spurTo = daisy.X + math.sqrt(R * R - 60 ^ 2) - 10
	local summitBridgeX = hilltop.X + 60
	local summitFrom = hilltop.Z + math.sqrt(R * R - 60 ^ 2) - 8
	local summitTo = windmill.Z - math.sqrt(R * R - 60 ^ 2) + 10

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
			arch = { v(-66, climb[1].top, -193.5), v(-66, climb[1].top, -186.5) },
		},
		{
			name = "Spur",
			title = "Windmill Spur",
			island = "Windmill",
			pips = 2,
			color = "spurArch",
			pads = { spurLedge },
			ledge = spurLedge,
			nooks = { spurNook },
			arch = {
				v(daisyEastGate.x + 5, daisy.Y, daisy.Z - 3.5),
				v(daisyEastGate.x + 5, daisy.Y, daisy.Z + 3.5),
			},
			wayDown = walkway("SpurWayDown", spurLedge, {
				v(spurFrom, windmill.Y, spurBridgeZ),
				v(spurTo, windmill.Y - 4, spurBridgeZ),
			}, v(spurTo - 4, daisy.Y, spurBridgeZ)),
			wayDownArch = { v(spurFrom, windmill.Y, spurBridgeZ - 3.5), v(spurFrom, windmill.Y, spurBridgeZ + 3.5) },
			wayDownText = "walk off the end: a long drop to Daisy island",
		},
		{
			name = "Summit",
			title = "Hilltop Summit",
			island = "Hilltop",
			pips = 3,
			color = "summitArch",
			pads = { summitLedge },
			ledge = summitLedge,
			nooks = { summitNook },
			arch = {
				v(windmill.X - 3.5, windmill.Y, windmillNorthGate.z - 5),
				v(windmill.X + 3.5, windmill.Y, windmillNorthGate.z - 5),
			},
			wayDown = walkway("SummitWayDown", summitLedge, {
				v(summitBridgeX, hilltop.Y, summitFrom),
				v(summitBridgeX, hilltop.Y - 4, summitTo),
			}, v(summitBridgeX, windmill.Y, summitTo + 4)),
			wayDownArch = {
				v(summitBridgeX - 3.5, hilltop.Y, summitFrom),
				v(summitBridgeX + 3.5, hilltop.Y, summitFrom),
			},
			wayDownText = "walk off the end: a long drop to Windmill island",
		},
	}
	layout.zoneBoard = { x = -40, z = -178, top = B1 }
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
